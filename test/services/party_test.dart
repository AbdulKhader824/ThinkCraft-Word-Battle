import 'dart:math';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/bomb_room.dart';
import 'package:thinkcraft_word_battle/models/impostor_room.dart';
import 'package:thinkcraft_word_battle/models/party_room.dart';
import 'package:thinkcraft_word_battle/services/game_service.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_discovery.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/online/online_rooms.dart';
import 'package:thinkcraft_word_battle/services/party/app_party_service.dart';
import 'package:thinkcraft_word_battle/services/party/party_client.dart';
import 'package:thinkcraft_word_battle/services/party/party_codec.dart';
import 'package:thinkcraft_word_battle/services/party/party_engine.dart';
import 'package:thinkcraft_word_battle/services/party/party_service.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_client.dart';
import 'package:thinkcraft_word_battle/services/rules/party_games.dart';

import '../fakes.dart';
import '../memory_relay.dart';

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

final _relayUri = Uri.parse('wss://relay.example');

/// One pretend Wi-Fi network with a pretend relay, shared by every phone.
class _World {
  final server = MemoryServer();
  final finder = FakeRoomFinder();
  final beacon = FakeRoomBeacon();
  final relay = MemoryRelay();

  OnlineRooms online(int seed) => OnlineRooms(
    openSocket: relay.open,
    relay: _relayUri,
    random: Random(seed),
  );

  /// What each phone was told, by seed.
  final notices = <int, List<String>>{};

  AppPartyService phone({int seed = 1, bool withOnline = true}) {
    return AppPartyService(
      onNotice: (notices[seed] = []).add,
      engine: PartyEngine(random: Random(seed)),
      finder: finder,
      beacon: beacon,
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
      online: withOnline ? online(seed) : null,
      nearbyWait: const Duration(milliseconds: 50),
    );
  }

  /// Hears [host]'s nearby room announced, as a guest's phone would.
  Future<void> hear(AppPartyService host) async {
    await _settle();
    finder.show([beacon.describe!()]);
  }
}

void main() {
  late _World world;

  setUp(() => world = _World());

  group('a nearby Party Room', () {
    test('friends join with only the code', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
      await world.hear(host);
      expect(world.beacon.describe!().game, NearbyRoomInfo.party);

      final riya = world.phone(seed: 2);
      await riya.joinRoom(
        playerName: 'Riya',
        avatarIndex: 2,
        roomCode: host.room!.code,
      );
      await _settle();

      expect(riya.isOnline, isFalse);
      expect(riya.room!.players.map((p) => p.name), ['Sam', 'Riya']);
      expect(host.room!.players.map((p) => p.name), ['Sam', 'Riya']);
      expect(riya.localPlayerId, isNot(PartyEngine.hostId));
      expect(host.room!.host.name, 'Sam');
    });

    test('a full room turns friends away, and stops being announced', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 2);
      await world.hear(host);
      final code = host.room!.code;

      await world
          .phone(seed: 2)
          .joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: code);
      await _settle();
      expect(world.beacon.announcing, isFalse);

      // Someone who heard it before it filled up still tries.
      await expectLater(
        world
            .phone(seed: 3)
            .joinRoom(playerName: 'Kai', avatarIndex: 3, roomCode: code),
        throwsA(
          isA<JoinRefused>().having(
            (e) => e.message,
            'message',
            'That room is full.',
          ),
        ),
      );
    });

    test('a phone that came for one game is told it is a Party Room', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);

      final bomb = BombClient(connect: world.server.connect);
      await expectLater(
        bomb.join(
          address: 'host',
          port: nearbyGamePort,
          roomCode: host.room!.code,
          playerName: 'Riya',
          avatarIndex: 2,
        ),
        throwsA(
          isA<JoinRefused>().having(
            (e) => e.message,
            'message',
            contains('Party Room'),
          ),
        ),
      );
    });

    test(
      'a guest who leaves is gone; the host leaving closes the room',
      () async {
        final host = world.phone();
        await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
        await world.hear(host);
        final code = host.room!.code;
        final riya = world.phone(seed: 2);
        final kai = world.phone(seed: 3);
        await riya.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: code);
        await kai.joinRoom(playerName: 'Kai', avatarIndex: 3, roomCode: code);
        await _settle();
        expect(host.room!.players, hasLength(3));

        await riya.leaveRoom();
        await _settle();
        expect(riya.room, isNull);
        expect(host.room!.players.map((p) => p.name), ['Sam', 'Kai']);
        expect(kai.room!.players.map((p) => p.name), ['Sam', 'Kai']);

        await host.leaveRoom();
        await _settle();
        expect(host.room, isNull);
        expect(kai.room, isNull);
      },
    );

    test(
      'a guest who drops keeps their seat and comes back as themselves',
      () async {
        final host = world.phone();
        await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
        final riya = PartyClient(
          connect: world.server.connect,
          reconnectGap: const Duration(milliseconds: 10),
        );
        await riya.join(
          address: 'host',
          port: nearbyGamePort,
          roomCode: host.room!.code,
          playerName: 'Riya',
          avatarIndex: 2,
        );
        await _settle();
        final riyaId = riya.localPlayerId!;

        // The host notices first: Riya is away but keeps her seat.
        world.server.guestLinks.last.otherEnd.dropThisSide();
        await _settle();
        expect(host.room!.isAway(riyaId), isTrue);
        expect(host.room!.players, hasLength(2));

        // Her phone notices too, and reconnects as the same player.
        world.server.guestLinks.first.drop();
        await _settle();
        await _settle();
        expect(riya.localPlayerId, riyaId);
        expect(host.room!.isAway(riyaId), isFalse);
        expect(riya.room!.awayIds, isEmpty);
      },
    );

    test('a code nobody announces nearby, with no online rooms, '
        'is explained', () async {
      final guest = world.phone(withOnline: false);
      await expectLater(
        guest.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: 'XYZ789'),
        throwsA(
          isA<JoinRefused>().having(
            (e) => e.message,
            'message',
            contains('No room XYZ789 found nearby'),
          ),
        ),
      );
      expect(world.finder.listening, isFalse);
    });
  });

  group('an online Party Room', () {
    test('friends anywhere join with only the code', () async {
      final host = world.phone();
      await host.createRoom(
        playerName: 'Sam',
        avatarIndex: 1,
        capacity: 4,
        online: true,
      );
      final code = host.room!.code;
      expect(host.isOnline, isTrue);
      expect(world.relay.hasRoom(code), isTrue);
      // Online rooms aren't announced on the Wi-Fi.
      expect(world.beacon.announcing, isFalse);

      // Not heard nearby, so the guest's phone looks online.
      final riya = world.phone(seed: 2);
      await riya.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: code);
      await _settle();

      expect(riya.isOnline, isTrue);
      expect(riya.room!.players.map((p) => p.name), ['Sam', 'Riya']);
      expect(host.room!.players.map((p) => p.name), ['Sam', 'Riya']);
      expect(
        world.relay.opened.last.queryParameters['game'],
        PartyMessage.game,
      );
    });

    test('a code with no room online is explained', () async {
      final guest = world.phone();
      await expectLater(
        guest.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: 'XYZ789'),
        throwsA(
          isA<JoinRefused>().having(
            (e) => e.message,
            'message',
            contains('no room with that code'),
          ),
        ),
      );
      expect(guest.room, isNull);
    });
  });

  group('when the room ends', () {
    test('friends hear the host closed it; nobody hears about leaving '
        'on purpose', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
      await world.hear(host);
      final code = host.room!.code;
      final riya = world.phone(seed: 2);
      final kai = world.phone(seed: 3);
      await riya.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: code);
      await kai.joinRoom(playerName: 'Kai', avatarIndex: 3, roomCode: code);
      await _settle();

      await kai.leaveRoom();
      await host.leaveRoom();
      await _settle();
      expect(riya.room, isNull);
      expect(world.notices[2], [partyClosedBy('Sam')]);
      expect(world.notices[3], isEmpty);
      expect(world.notices[1], isEmpty);
    });

    test('a friend whose connection is gone for good is told', () {
      fakeAsync((async) {
        final host = world.phone();
        final riya = world.phone(seed: 2);
        host.createRoom(
          playerName: 'Sam',
          avatarIndex: 1,
          capacity: 4,
          online: true,
        );
        async.elapse(const Duration(seconds: 1));
        riya.joinRoom(
          playerName: 'Riya',
          avatarIndex: 2,
          roomCode: host.room!.code,
        );
        async.elapse(const Duration(seconds: 1));
        expect(riya.room, isNotNull);

        world.relay.reachable = false;
        world.relay.guestSockets.last.drop();
        async.elapse(const Duration(minutes: 1));
        expect(riya.room, isNull);
        expect(world.notices[2], [partyConnectionLost]);
        expect(host.room!.players, hasLength(2));
      });
    });

    test('an online room shows when it closes, and everyone is told why '
        'when it reaches 2 hours', () {
      fakeAsync((async) {
        final host = world.phone();
        final riya = world.phone(seed: 2);
        host.createRoom(
          playerName: 'Sam',
          avatarIndex: 1,
          capacity: 4,
          online: true,
        );
        async.elapse(const Duration(seconds: 1));
        final code = host.room!.code;
        riya.joinRoom(playerName: 'Riya', avatarIndex: 2, roomCode: code);
        async.elapse(const Duration(seconds: 1));

        final left = riya.room!.closesAt!.difference(clock.now());
        expect(left.inMinutes, inInclusiveRange(118, 119));
        expect(host.room!.closesAt, isNotNull);

        async.elapse(const Duration(hours: 2));
        world.relay.expire(code);
        async.elapse(const Duration(minutes: 1));
        expect(host.room, isNull);
        expect(riya.room, isNull);
        expect(world.notices[1], [onlineRoomExpired]);
        expect(world.notices[2], [onlineRoomExpired]);
      });
    });

    test('a nearby room never closes by itself', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
      expect(host.room!.closesAt, isNull);
    });
  });

  test('rooms travel between phones unchanged', () {
    final engine = PartyEngine(random: Random(4))
      ..createRoom(hostName: 'Sam', avatarIndex: 1, capacity: 5);
    final id = engine.addPlayer(name: 'Riya', avatarIndex: 2);
    engine.setAway(id, away: true);

    final copy = PartyCodec.decode(PartyCodec.encode(engine.room!));
    expect(copy.code, engine.room!.code);
    expect(copy.capacity, 5);
    expect(copy.players.map((p) => (p.id, p.name, p.isHost)), [
      (PartyEngine.hostId, 'Sam', true),
      (id, 'Riya', false),
    ]);
    expect(copy.awayIds, {id});
    expect(copy.emptySeats, 3);
    expect(copy.closesAt, isNull);
    expect(PartyRoom.minPlayers, 2);

    // An online room's closing time travels as time left.
    final closing = PartyEngine()
      ..createRoom(
        hostName: 'Sam',
        avatarIndex: 1,
        capacity: 4,
        closesAt: DateTime.now().add(const Duration(minutes: 30)),
      );
    final left = PartyCodec.decode(PartyCodec.encode(closing.room!)).closesAt!
        .difference(DateTime.now());
    expect(left.inMinutes, inInclusiveRange(29, 30));
  });

  group('picking a game', () {
    test('the host picks, friends see it and get ready, and the host can '
        'start', () async {
      final host = world.phone();
      await host.createRoom(playerName: 'Sam', avatarIndex: 1, capacity: 4);
      await world.hear(host);
      final riya = world.phone(seed: 2);
      await riya.joinRoom(
        playerName: 'Riya',
        avatarIndex: 2,
        roomCode: host.room!.code,
      );
      await _settle();
      expect(PartyGames.canStart(host.room!), isFalse);

      await host.setPicking(true);
      await _settle();
      expect(riya.room!.picking, isTrue);

      final settings = PartyGames.encodeBomb(
        BombSettings(lives: 3, level: PuzzleLevel.hard),
      );
      await host.pickGame(PartyGames.passTheBomb, settings);
      await _settle();
      expect(riya.room!.picking, isFalse);
      expect(riya.room!.game, PartyGames.passTheBomb);
      expect(riya.room!.settings, settings);
      expect(PartyGames.canStart(host.room!), isFalse);

      await riya.setReady(true);
      await _settle();
      expect(host.room!.playerOrNull(riya.localPlayerId!)!.isReady, isTrue);
      expect(PartyGames.canStart(host.room!), isTrue);

      // Another game means everyone agrees again.
      await host.pickGame(
        PartyGames.mostLikelyTo,
        PartyGames.defaults(PartyGames.mostLikelyTo),
      );
      await _settle();
      expect(riya.room!.players.last.isReady, isFalse);
      // And it needs 3 players, so ready or not, it can't start yet.
      await riya.setReady(true);
      await _settle();
      expect(PartyGames.canStart(host.room!), isFalse);
    });

    test('only the host picks, and nobody is ready before there is a game', () {
      final engine = PartyEngine(random: Random(3))
        ..createRoom(hostName: 'Sam', avatarIndex: 1, capacity: 4);
      final id = engine.addPlayer(name: 'Riya', avatarIndex: 2);
      engine.setReady(id, true);
      expect(engine.room!.playerOrNull(id)!.isReady, isFalse);

      expect(
        () => engine.pickGame(PartyGames.passTheBomb, {'lives': 9}),
        throwsA(anything),
      );
      expect(engine.room!.game, isNull);
    });

    test("away friends don't hold the start up", () {
      final engine = PartyEngine(random: Random(3))
        ..createRoom(hostName: 'Sam', avatarIndex: 1, capacity: 4);
      final riya = engine.addPlayer(name: 'Riya', avatarIndex: 2);
      final kai = engine.addPlayer(name: 'Kai', avatarIndex: 3);
      engine.pickGame(
        PartyGames.passTheBomb,
        PartyGames.defaults(PartyGames.passTheBomb),
      );
      engine.setReady(riya, true);
      expect(PartyGames.canStart(engine.room!), isFalse);
      engine.setAway(kai, away: true);
      expect(PartyGames.canStart(engine.room!), isTrue);
      // But a game needs enough players actually here.
      engine.setAway(riya, away: true);
      expect(PartyGames.canStart(engine.room!), isFalse);
    });

    test("every game's standard settings are valid and described", () {
      final expected = {
        PartyGames.wordBattle: '3 rounds · 90 seconds · 4 categories',
        PartyGames.guessTheDrawing:
            '2 rounds · 80 seconds to draw · '
            'Easy words',
        PartyGames.theImpostor:
            '5 rounds · 20 seconds a clue · '
            '2 clue turns',
        PartyGames.mostLikelyTo: '10 questions · every topic',
        PartyGames.passTheBomb: '2 lives each · Easy puzzles',
      };
      for (final game in PartyGames.all) {
        final settings = PartyGames.defaults(game);
        PartyGames.check(game, settings);
        expect(PartyGames.describe(game, settings), expected[game]);
      }
      expect(
        PartyGames.describe(
          PartyGames.passTheBomb,
          PartyGames.encodeBomb(BombSettings(lives: 1)),
        ),
        '1 life each · Easy puzzles',
      );
      expect(PartyGames.minPlayers(PartyGames.theImpostor), 3);
      expect(PartyGames.minPlayers(PartyGames.passTheBomb), 2);
    });

    test('the picked game travels between phones', () {
      final engine = PartyEngine(random: Random(4))
        ..createRoom(hostName: 'Sam', avatarIndex: 1, capacity: 5);
      engine.pickGame(
        PartyGames.theImpostor,
        PartyGames.defaults(PartyGames.theImpostor),
      );
      final copy = PartyCodec.decode(PartyCodec.encode(engine.room!));
      expect(copy.game, PartyGames.theImpostor);
      expect(copy.settings, PartyGames.defaults(PartyGames.theImpostor));
      expect(
        PartyGames.impostorSettings(copy.settings!).topics,
        ImpostorTopic.values.toSet(),
      );
    });
  });
}
