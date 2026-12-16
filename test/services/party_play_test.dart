import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/bomb_room.dart';
import 'package:thinkcraft_word_battle/services/app_game_service.dart';
import 'package:thinkcraft_word_battle/services/drawing/app_drawing_service.dart';
import 'package:thinkcraft_word_battle/services/drawing/drawing_engine.dart';
import 'package:thinkcraft_word_battle/services/impostor/app_impostor_service.dart';
import 'package:thinkcraft_word_battle/services/impostor/impostor_engine.dart';
import 'package:thinkcraft_word_battle/services/local_game_service.dart';
import 'package:thinkcraft_word_battle/services/most_likely/app_most_likely_service.dart';
import 'package:thinkcraft_word_battle/services/most_likely/most_likely_engine.dart';
import 'package:thinkcraft_word_battle/services/party/party_game.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/online/online_rooms.dart';
import 'package:thinkcraft_word_battle/services/party/app_party_service.dart';
import 'package:thinkcraft_word_battle/services/party/party_engine.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/app_bomb_service.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_engine.dart';
import 'package:thinkcraft_word_battle/services/rules/party_games.dart';

import '../fakes.dart';
import '../memory_relay.dart';

Future<void> _settle([int times = 1]) async {
  for (var i = 0; i < times; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// One pretend Wi-Fi network and relay. Each phone has a Party Room service
/// and the games it can play inside it.
class _World {
  final server = MemoryServer();
  final finder = FakeRoomFinder();
  final beacon = FakeRoomBeacon();
  final relay = MemoryRelay();

  OnlineRooms _online(int seed) => OnlineRooms(
    openSocket: relay.open,
    relay: Uri.parse('wss://relay.example'),
    random: Random(seed),
  );

  _Phone phone(int seed) {
    final bomb = AppBombService(
      engine: BombEngine(random: Random(seed)),
      finder: finder,
      beacon: beacon,
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
    );
    final others = <String, PartyGame>{
      PartyGames.wordBattle: AppGameService(
        engine: LocalGameService(random: Random(seed)),
        finder: finder,
        beacon: beacon,
        startServer: () async => server,
        connect: server.connect,
        findAddress: () async => '192.168.1.5',
      ),
      PartyGames.mostLikelyTo: AppMostLikelyService(
        engine: MostLikelyEngine(random: Random(seed)),
        finder: finder,
        beacon: beacon,
        startServer: () async => server,
        connect: server.connect,
        findAddress: () async => '192.168.1.5',
      ),
      PartyGames.theImpostor: AppImpostorService(
        engine: ImpostorEngine(random: Random(seed)),
        finder: finder,
        beacon: beacon,
        startServer: () async => server,
        connect: server.connect,
        findAddress: () async => '192.168.1.5',
      ),
      PartyGames.guessTheDrawing: AppDrawingService(
        engine: DrawingEngine(random: Random(seed)),
        finder: finder,
        beacon: beacon,
        startServer: () async => server,
        connect: server.connect,
        findAddress: () async => '192.168.1.5',
      ),
    };
    final party = AppPartyService(
      engine: PartyEngine(random: Random(seed)),
      finder: finder,
      beacon: beacon,
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
      online: _online(seed),
      nearbyWait: const Duration(milliseconds: 50),
      games: {PartyGames.passTheBomb: bomb, ...others},
      startWithin: const Duration(milliseconds: 300),
    );
    return _Phone(party, bomb, others);
  }

  /// A host with [guests] friends who joined, in a room where the host
  /// picked Pass the Bomb and everyone is ready.
  Future<(_Phone, List<_Phone>)> readyRoom({
    int guests = 1,
    bool online = false,
    String game = PartyGames.passTheBomb,
  }) async {
    final host = phone(1);
    await host.party.createRoom(
      playerName: 'Sam',
      avatarIndex: 1,
      capacity: 4,
      online: online,
    );
    await _settle();
    if (!online) finder.show([beacon.describe!()]);
    final friends = <_Phone>[];
    for (var i = 0; i < guests; i++) {
      final friend = phone(i + 2);
      await friend.party.joinRoom(
        playerName: 'Friend$i',
        avatarIndex: i,
        roomCode: host.party.room!.code,
      );
      friends.add(friend);
    }
    await _settle();
    await host.party.pickGame(
      game,
      game == PartyGames.passTheBomb
          ? PartyGames.encodeBomb(BombSettings(lives: 1))
          : PartyGames.defaults(game),
    );
    await _settle();
    for (final friend in friends) {
      await friend.party.setReady(true);
    }
    await _settle();
    return (host, friends);
  }
}

class _Phone {
  _Phone(this.party, this.bomb, this.games);

  final AppPartyService party;
  final AppBombService bomb;
  final Map<String, PartyGame> games;
}

void main() {
  late _World world;

  setUp(() => world = _World());

  for (final online in [false, true]) {
    final where = online ? 'online' : 'nearby';

    test('Start moves everyone into the game, which starts by itself '
        '($where)', () async {
      final (host, [riya]) = await world.readyRoom(online: online);
      expect(PartyGames.canStart(host.party.room!), isTrue);

      await host.party.startGame();
      await _settle(5);

      expect(host.party.room!.isPlaying, isTrue);
      expect(riya.party.room!.playingIds, {
        PartyEngine.hostId,
        riya.party.localPlayerId,
      });
      // Both phones are in the same game, and it skipped its lobby.
      expect(host.bomb.room!.phase, isNot(BombPhase.lobby));
      expect(riya.bomb.room!.phase, isNot(BombPhase.lobby));
      expect(riya.bomb.room!.code, host.party.room!.code);
      expect(riya.bomb.room!.settings.lives, 1);
      expect(riya.bomb.room!.players.map((p) => p.name), ['Sam', 'Friend0']);
      // The game borrows the room's code and isn't announced on its own.
      expect(world.beacon.describe?.call().game, isNot('pass_the_bomb'));
    });
  }

  for (final game in [
    PartyGames.wordBattle,
    PartyGames.guessTheDrawing,
    PartyGames.theImpostor,
    PartyGames.mostLikelyTo,
  ]) {
    test('$game starts from the room and ends back in it', () async {
      final (host, friends) = await world.readyRoom(guests: 2, game: game);
      await host.party.startGame();
      await _settle(8);

      for (final phone in [host, ...friends]) {
        final dynamic room = phone.games[game]!.room;
        expect(room, isNotNull);
        expect((room.phase as Enum).name, isNot('lobby'));
        expect(room.players.length, 3);
        expect(room.code, host.party.room!.code);
      }

      await host.party.backToRoom();
      await _settle(5);
      for (final phone in [host, ...friends]) {
        expect(phone.games[game]!.room, isNull);
        expect(phone.party.room!.isPlaying, isFalse);
      }
    });
  }

  test('the bomb holder plays over the room\'s connection', () async {
    final (host, [riya]) = await world.readyRoom();
    await host.party.startGame();
    await _settle(5);

    // Whoever holds the bomb solves their puzzle; the other phone sees
    // the bomb pass to them.
    final holder = host.bomb.room!.holderId == PartyEngine.hostId ? host : riya;
    final other = identical(holder, host) ? riya : host;
    final puzzle = holder.bomb.room!.puzzle!;
    await holder.bomb.answer(holder.bomb.room!.puzzleNumber, puzzle.answer);
    await _settle(3);
    expect(other.bomb.room!.holderId, other.bomb.localPlayerId);
  });

  test('Back to Room on the host ends the game for everyone, ready for the '
      'next', () async {
    final (host, [riya]) = await world.readyRoom();
    await host.party.startGame();
    await _settle(5);

    await host.party.backToRoom();
    await _settle(5);

    expect(host.bomb.room, isNull);
    expect(riya.bomb.room, isNull);
    expect(host.party.room!.isPlaying, isFalse);
    expect(riya.party.room!.isPlaying, isFalse);
    // Still together, the same game picked, and friends get ready again.
    expect(riya.party.room!.players, hasLength(2));
    expect(riya.party.room!.game, PartyGames.passTheBomb);
    expect(riya.party.room!.players.last.isReady, isFalse);

    // And another game starts the same way.
    await riya.party.setReady(true);
    await _settle();
    await host.party.startGame();
    await _settle(5);
    expect(riya.party.room!.match, 2);
    expect(riya.bomb.room!.phase, isNot(BombPhase.lobby));
  });

  test('a friend who goes back early leaves the game, not the room', () async {
    final (host, [riya, kai]) = await world.readyRoom(guests: 2);
    await host.party.startGame();
    await _settle(5);
    expect(host.bomb.room!.players, hasLength(3));

    await kai.party.backToRoom();
    await _settle(5);

    expect(kai.bomb.room, isNull);
    expect(kai.party.room!.isPlaying, isTrue);
    expect(kai.party.inGame, isFalse);
    expect(host.bomb.room!.players.map((p) => p.name), ['Sam', 'Friend0']);
    expect(riya.bomb.room, isNotNull);
    expect(host.party.room!.players, hasLength(3));
  });

  test('a friend whose phone never joins is left out after the wait', () async {
    final (host, [riya, kai]) = await world.readyRoom(guests: 2);
    // Kai's phone loses the room's connection just as the game starts, so
    // it can't join; the game starts without Kai once the wait is over.
    world.server.guestLinks.last.dropThisSide();
    await _settle();
    await host.party.startGame();
    await _settle(25);

    expect(riya.bomb.room!.phase, isNot(BombPhase.lobby));
    expect(host.bomb.room!.players.map((p) => p.name), ['Sam', 'Friend0']);
    expect(kai.bomb.room, isNull);
  });

  test('a friend whose connection drops mid-game comes back into it', () async {
    final (host, [riya]) = await world.readyRoom();
    await host.party.startGame();
    await _settle(5);
    final riyaId = riya.bomb.localPlayerId!;

    world.server.guestLinks.last.drop();
    await _settle(3);
    expect(host.bomb.room!.awayIds, contains(riyaId));

    // The room reconnects by itself, then the game does through it.
    for (var i = 0; i < 400 && host.bomb.room!.awayIds.isNotEmpty; i++) {
      await _settle();
    }
    expect(host.bomb.room!.awayIds, isEmpty);
    expect(riya.bomb.localPlayerId, riyaId);
    expect(riya.bomb.room!.phase, isNot(BombPhase.lobby));
    expect(host.party.room!.awayIds, isEmpty);
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('a game played to the end waits on its results until Back to Room', () {
    fakeAsync((async) {
      late _Phone host;
      late _Phone riya;
      world.readyRoom().then((phones) {
        host = phones.$1;
        riya = phones.$2.single;
      });
      async.elapse(const Duration(seconds: 1));
      host.party.startGame();
      async.elapse(const Duration(seconds: 1));
      expect(host.bomb.room!.phase, isNot(BombPhase.lobby));

      // Nobody answers: with 1 life each, the first boom ends the game.
      async.elapse(const Duration(minutes: 3));
      expect(host.bomb.room!.phase, BombPhase.results);
      expect(riya.bomb.room!.phase, BombPhase.results);
      expect(host.party.room!.isPlaying, isTrue);
      expect(riya.party.room!.isPlaying, isTrue);

      // And stays there, however long they look at it.
      async.elapse(const Duration(minutes: 5));
      expect(host.bomb.room!.phase, BombPhase.results);
      expect(riya.bomb.room!.phase, BombPhase.results);
      expect(host.party.room!.isPlaying, isTrue);
    });
  });

  test('a friend who joins while a game is on waits in the room, and '
      'plays the next one', () async {
    final (host, [riya]) = await world.readyRoom();
    await host.party.startGame();
    await _settle(5);

    final kai = world.phone(5);
    await kai.party.joinRoom(
      playerName: 'Kai',
      avatarIndex: 5,
      roomCode: host.party.room!.code,
    );
    await _settle(3);
    final kaiId = kai.party.localPlayerId!;
    expect(kai.party.room!.isPlaying, isTrue);
    expect(kai.party.room!.playingIds, isNot(contains(kaiId)));
    expect(kai.party.inGame, isFalse);
    expect(kai.bomb.room, isNull);
    expect(host.bomb.room!.players.map((p) => p.name), ['Sam', 'Friend0']);

    await host.party.backToRoom();
    await _settle(5);
    expect(host.party.room!.isPlaying, isFalse);
    await riya.party.setReady(true);
    await kai.party.setReady(true);
    await _settle();
    await host.party.startGame();
    await _settle(5);
    expect(kai.bomb.room!.players.map((p) => p.name), [
      'Sam',
      'Friend0',
      'Kai',
    ]);
  });

  test('the host leaving the room ends the game too', () async {
    final (host, [riya]) = await world.readyRoom();
    await host.party.startGame();
    await _settle(5);

    await host.party.leaveRoom();
    await _settle(5);
    expect(host.bomb.room, isNull);
    expect(riya.bomb.room, isNull);
    expect(riya.party.room, isNull);
  });
}
