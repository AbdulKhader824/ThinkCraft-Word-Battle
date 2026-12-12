import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/bomb_room.dart';
import 'package:thinkcraft_word_battle/services/game_service.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/nearby/refusal.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_client.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_codec.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_engine.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_host.dart';
import 'package:thinkcraft_word_battle/services/rules/bomb_rules.dart';

const host = BombEngine.hostId;

/// A host engine with [guests] players joined and ready.
BombEngine engineWith(int guests, {BombSettings? settings, int seed = 2}) {
  final engine = BombEngine(random: Random(seed))
    ..createRoom(
      hostName: 'Sam',
      avatarIndex: 0,
      capacity: 8,
      settings: settings ?? BombSettings(),
    );
  for (var number = 1; number <= guests; number++) {
    final id = engine.addPlayer(name: 'P$number', avatarIndex: number);
    engine.setReady(id, true);
  }
  return engine;
}

/// The holder answers their puzzle, right or wrong.
void answer(BombEngine engine, {required bool right}) {
  final room = engine.room!;
  final puzzle = room.puzzle!;
  final choice = right ? puzzle.answer : (puzzle.answer + 1) % 4;
  engine.answer(room.holderId!, room.puzzleNumber, choice);
}

/// Runs the fuse out, then the boom.
void explode(BombEngine engine, FakeAsync async) {
  async.elapse(engine.fuseEnd!.difference(clock.now()));
  async.elapse(BombRoom.boomTime);
}

void main() {
  group('engine', () {
    test('two ready players can start; a full or started room refuses', () {
      final engine = BombEngine()
        ..createRoom(
          hostName: 'Sam',
          avatarIndex: 0,
          capacity: 2,
          settings: BombSettings(),
        );
      expect(engine.room!.canStart, isFalse);
      final riya = engine.addPlayer(name: 'Riya', avatarIndex: 1);
      expect(
        () => engine.addPlayer(name: 'Ali', avatarIndex: 2),
        throwsA(isA<JoinRefused>()),
      );
      expect(engine.room!.canStart, isFalse);
      engine.setReady(riya, true);
      expect(engine.room!.canStart, isTrue);
      engine.startGame(host);
      expect(engine.room!.phase, BombPhase.fuse);
      expect(engine.room!.bombNumber, 1);
      engine.dispose();
    });

    test('only the holder gets the puzzle, and nobody learns the fuse', () {
      fakeAsync((async) {
        final engine = engineWith(2)..startGame(host);
        final room = engine.room!;
        final holder = room.holderId!;
        final other = room.players.firstWhere((p) => p.id != holder).id;
        expect(engine.roomFor(holder)!.puzzle, isNotNull);
        expect(engine.roomFor(other)!.puzzle, isNull);
        expect(room.deadline, isNull);
        final fuse = engine.fuseEnd!.difference(clock.now());
        expect(fuse, greaterThanOrEqualTo(BombRoom.fuseShortest));
        expect(fuse, lessThanOrEqualTo(BombRoom.fuseLongest));
        // What travels to other phones carries no puzzle and no fuse.
        final sent = BombCodec.encode(engine.roomFor(other)!);
        expect(sent['puzzle'], isNull);
        expect(sent['msLeft'], isNull);
        engine.dispose();
      });
    });

    test('a right answer passes the bomb, never back to the passer', () {
      fakeAsync((async) {
        final engine = engineWith(3, seed: 5)..startGame(host);
        for (var i = 0; i < 20; i++) {
          final before = engine.room!;
          answer(engine, right: true);
          final after = engine.room!;
          expect(after.holderId, isNot(before.holderId));
          expect(after.passerId, before.holderId);
          // With 4 players there's always someone other than the passer.
          if (before.passerId != null) {
            expect(after.holderId, isNot(before.passerId));
          }
          expect(after.puzzleNumber, before.puzzleNumber + 1);
        }
        final total = engine.room!.passes.values.fold(0, (a, b) => a + b);
        expect(total, 20);
        engine.dispose();
      });
    });

    test('a wrong answer gives a new puzzle and a short lock', () {
      fakeAsync((async) {
        final engine = engineWith(1)..startGame(host);
        final holder = engine.room!.holderId!;
        answer(engine, right: false);
        final room = engine.room!;
        expect(room.holderId, holder);
        expect(room.lockedUntil, isNotNull);
        // Locked: even the right answer is ignored for now.
        answer(engine, right: true);
        expect(engine.room!.holderId, holder);
        async.elapse(BombRoom.wrongLock);
        answer(engine, right: true);
        expect(engine.room!.holderId, isNot(holder));
        engine.dispose();
      });
    });

    test('an answer to an old puzzle, or from someone else, is ignored', () {
      fakeAsync((async) {
        final engine = engineWith(1)..startGame(host);
        final room = engine.room!;
        final other = room.players.firstWhere((p) => p.id != room.holderId).id;
        engine.answer(other, room.puzzleNumber, room.puzzle!.answer);
        expect(engine.room!.holderId, room.holderId);
        engine.answer(room.holderId!, room.puzzleNumber - 1, 0);
        expect(engine.room!.puzzleNumber, room.puzzleNumber);
        engine.dispose();
      });
    });

    test('the ticking hurries near the end, then the bomb goes off', () {
      fakeAsync((async) {
        final engine = engineWith(2)..startGame(host);
        final left = engine.fuseEnd!.difference(clock.now());
        async.elapse(left - BombRoom.hurryTime - const Duration(seconds: 1));
        expect(engine.room!.hurry, isFalse);
        async.elapse(const Duration(seconds: 2));
        expect(engine.room!.hurry, isTrue);
        final holder = engine.room!.holderId!;
        async.elapse(BombRoom.hurryTime);
        final room = engine.room!;
        expect(room.phase, BombPhase.boom);
        expect(room.poppedId, holder);
        expect(room.livesLeft(holder), 1);
        expect(room.holderId, isNull);
        expect(room.deadline, isNotNull);
        async.elapse(BombRoom.boomTime);
        expect(engine.room!.phase, BombPhase.fuse);
        expect(engine.room!.bombNumber, 2);
        engine.dispose();
      });
    });

    test('out of lives is out; the last one standing wins', () {
      fakeAsync((async) {
        final engine = engineWith(2, settings: BombSettings(lives: 1))
          ..startGame(host);
        final first = engine.room!.holderId!;
        explode(engine, async);
        expect(engine.room!.isOut(first), isTrue);
        expect(engine.room!.outIds, [first]);
        // The bomb never goes to a player who is out.
        for (var i = 0; i < 10; i++) {
          expect(engine.room!.holderId, isNot(first));
          answer(engine, right: true);
        }
        final second = engine.room!.holderId!;
        explode(engine, async);
        final room = engine.room!;
        expect(room.phase, BombPhase.results);
        final places = BombRules.places(room);
        expect(places.first.place, 1);
        expect(places.first.playerId, isNot(anyOf(first, second)));
        expect(places[1], (playerId: second, place: 2));
        expect(places[2], (playerId: first, place: 3));
        expect(BombRules.quickest(room), isNotEmpty);

        engine.newGame(host);
        expect(engine.room!.phase, BombPhase.fuse);
        expect(engine.room!.outIds, isEmpty);
        expect(engine.room!.bombNumber, 1);
        engine.dispose();
      });
    });

    test('a holder who goes away or leaves passes the bomb on', () {
      fakeAsync((async) {
        final engine = engineWith(3)..startGame(host);
        // Make a guest the holder.
        while (engine.room!.holderId == host) {
          answer(engine, right: true);
        }
        final away = engine.room!.holderId!;
        engine.setAway(away, away: true);
        expect(engine.room!.holderId, isNot(away));
        // Away players aren't passed the bomb while others are here.
        for (var i = 0; i < 10; i++) {
          answer(engine, right: true);
          expect(engine.room!.holderId, isNot(away));
        }
        while (engine.room!.holderId == host) {
          answer(engine, right: true);
        }
        final leaver = engine.room!.holderId!;
        engine.removePlayer(leaver);
        expect(engine.room!.playerOrNull(leaver), isNull);
        expect(engine.room!.holderId, isNot(leaver));
        expect(engine.room!.phase, BombPhase.fuse);
        engine.dispose();
      });
    });

    test('too few players left ends the game; the host leaving closes it', () {
      fakeAsync((async) {
        final engine = engineWith(2, settings: BombSettings(lives: 1))
          ..startGame(host);
        explode(engine, async);
        final out = engine.room!.outIds.single;
        final standing = engine.room!.stillIn
            .map((p) => p.id)
            .where((id) => id != host)
            .toList();
        if (standing.isNotEmpty) {
          // One of two players still in leaves: the other wins.
          engine.removePlayer(standing.single);
          expect(engine.room!.phase, BombPhase.results);
          expect(BombRules.places(engine.room!).first.playerId, host);
          expect(BombRules.places(engine.room!).last.playerId, out);
        }
        engine.removePlayer(host);
        expect(engine.room, isNull);
        engine.dispose();
      });
    });

    test('the codec round-trips a room', () {
      fakeAsync((async) {
        final engine = engineWith(2, settings: BombSettings(lives: 3))
          ..startGame(host);
        answer(engine, right: false);
        final holder = engine.room!.holderId!;
        final view = engine.roomFor(holder)!;
        final back = BombCodec.decode(BombCodec.encode(view));
        expect(back.phase, BombPhase.fuse);
        expect(back.holderId, holder);
        expect(back.puzzle!.prompt, view.puzzle!.prompt);
        expect(back.puzzle!.options, view.puzzle!.options);
        expect(back.puzzleNumber, view.puzzleNumber);
        expect(back.settings.lives, 3);
        expect(back.settings.level, PuzzleLevel.easy);
        expect(
          back.lockedUntil!.difference(view.lockedUntil!).inSeconds.abs(),
          lessThan(2),
        );
        explode(engine, async);
        final boom = BombCodec.decode(BombCodec.encode(engine.roomFor(host)!));
        expect(boom.livesLost, engine.room!.livesLost);
        expect(boom.poppedId, engine.room!.poppedId);
        engine.dispose();
      });
    });
  });

  group('nearby', () {
    test('a guest gets the bomb, answers, and passes it', () {
      fakeAsync((async) {
        final engine = BombEngine(random: Random(4))
          ..createRoom(
            hostName: 'Sam',
            avatarIndex: 0,
            capacity: 4,
            settings: BombSettings(),
          );
        final server = MemoryServer();
        final bombHost = BombHost(engine: engine, server: server)..start();
        final guest = BombClient(connect: server.connect);
        unawaited(
          guest.join(
            address: 'host',
            port: nearbyGamePort,
            roomCode: engine.room!.code,
            playerName: 'Riya',
            avatarIndex: 2,
          ),
        );
        async.flushMicrotasks();
        unawaited(guest.setReady(true));
        async.flushMicrotasks();
        engine.startGame(host);
        async.flushMicrotasks();
        final riya = guest.localPlayerId!;
        if (engine.room!.holderId == host) {
          answer(engine, right: true);
          async.flushMicrotasks();
        }
        final seen = guest.room!;
        expect(seen.holderId, riya);
        expect(seen.puzzle, isNotNull);

        unawaited(guest.answer(seen.puzzleNumber, seen.puzzle!.answer));
        async.flushMicrotasks();
        expect(engine.room!.holderId, host);
        expect(guest.room!.puzzle, isNull);
        expect(guest.room!.passerId, riya);

        engine.close();
        async.flushMicrotasks();
        expect(guest.room, isNull);
        unawaited(bombHost.stop());
        guest.dispose();
      });
    });

    test("another game's phone is turned away", () {
      fakeAsync((async) {
        final engine = engineWith(0);
        final server = MemoryServer();
        BombHost(engine: engine, server: server).start();
        late NearbyLink link;
        unawaited(server.connect('host', 1).then((value) => link = value));
        async.flushMicrotasks();
        final replies = <Map<String, Object?>>[];
        link.messages.listen(replies.add);
        link.send({
          't': 'join',
          'game': 'most_likely_to',
          'v': 1,
          'code': engine.room!.code,
        });
        async.flushMicrotasks();
        expect(replies.single['t'], 'refused');
      });
    });

    test('a phone on a newer version is told the host must update', () {
      fakeAsync((async) {
        final engine = engineWith(0);
        final server = MemoryServer();
        BombHost(engine: engine, server: server).start();
        late NearbyLink link;
        unawaited(server.connect('host', 1).then((value) => link = value));
        async.flushMicrotasks();
        final replies = <Map<String, Object?>>[];
        link.messages.listen(replies.add);
        link.send({
          't': 'join',
          'game': 'pass_the_bomb',
          'v': 2,
          'code': engine.room!.code,
        });
        async.flushMicrotasks();
        expect(replies.single, {
          't': 'refused',
          'reason': Refusal.hostOlder,
          'v': 1,
          'why': 'version',
        });
      });
    });
  });
}
