import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/models/bomb_room.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/app_bomb_service.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_client.dart';
import 'package:thinkcraft_word_battle/services/pass_the_bomb/bomb_engine.dart';
import 'package:thinkcraft_word_battle/services/sound_service.dart';

import '../../fakes.dart';
import '../../helpers.dart';

const _host = BombEngine.hostId;

/// A Pass the Bomb service on a pretend network, with guest phones that
/// can join it.
class _Table {
  _Table({int seed = 3}) : engine = BombEngine(random: Random(seed)) {
    service = AppBombService(
      engine: engine,
      finder: finder,
      beacon: beacon,
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
    );
  }

  final BombEngine engine;
  final server = MemoryServer();
  final finder = FakeRoomFinder();
  final beacon = FakeRoomBeacon();
  late final AppBombService service;

  /// A friend's phone joins and gets ready.
  Future<BombClient> friendJoins(WidgetTester tester, String name) async {
    final guest = BombClient(connect: server.connect);
    await tester.runAsync(
      () => guest.join(
        address: 'host',
        port: nearbyGamePort,
        roomCode: engine.room!.code,
        playerName: name,
        avatarIndex: 3,
      ),
    );
    await guest.setReady(true);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    return guest;
  }
}

/// Lets real (in-memory) network messages arrive until [done].
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var tries = 0; tries < 50 && !done(); tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _open(
  WidgetTester tester,
  _Table table, {
  FakeSoundPlayer? sounds,
}) async {
  await pumpGame(tester, bomb: table.service, sounds: sounds);
  await goToHome(tester);
}

/// Opens a room on this phone. Games start inside a Party Room, which
/// skips the game's own lobby, so the tests open one directly.
Future<void> _createRoom(
  WidgetTester tester,
  _Table table, {
  int lives = 2,
}) async {
  await tester.runAsync(
    () => table.service.createRoom(
      playerName: 'Sam',
      avatarIndex: 1,
      capacity: 4,
      settings: BombSettings(lives: lives),
    ),
  );
  await tester.pumpAndSettle();
}

/// The host starts the game once friends are in.
Future<void> _start(WidgetTester tester, _Table table) async {
  await tester.runAsync(table.service.startGame);
  await pumpFrames(tester);
}

/// Moves the bomb (from whoever has it) until [who] holds it.
Future<void> _passUntil(WidgetTester tester, _Table table, String who) async {
  for (var i = 0; i < 20 && table.engine.room!.holderId != who; i++) {
    final room = table.engine.room!;
    table.engine.answer(room.holderId!, room.puzzleNumber, room.puzzle!.answer);
    await _waitFor(tester, () => true);
  }
  await pumpFrames(tester);
}

void main() {
  testWidgets('a game: the holder solves to pass, then boom and results', (
    tester,
  ) async {
    final sounds = FakeSoundPlayer();
    final table = _Table();
    await _open(tester, table, sounds: sounds);
    await _createRoom(tester, table, lives: 1);
    final riya = await table.friendJoins(tester, 'Riya');
    await _start(tester, table);
    expect(currentRoute(tester), AppRoutes.bombPlay);
    expect(find.text('Bomb 1'), findsOneWidget);

    // On the host's phone, the host holds the bomb and solves the puzzle.
    await _passUntil(tester, table, _host);
    expect(find.text('You have the bomb!'), findsOneWidget);
    final puzzle = table.engine.room!.puzzle!;
    expect(find.text(puzzle.prompt), findsOneWidget);

    // A wrong answer first: a new puzzle, locked for a moment.
    final wrong = (puzzle.answer + 1) % 4;
    await tester.tap(find.byKey(ValueKey('option-$wrong')));
    await pumpFrames(tester);
    expect(find.byKey(const ValueKey('locked')), findsOneWidget);
    expect(sounds.played, contains(GameSound.invalid));
    expect(table.engine.room!.holderId, _host);

    // Once the lock is over (on the host's clock and the screen's), the
    // right answer passes it to Riya.
    await tester.runAsync(
      () => Future<void>.delayed(
        BombRoom.wrongLock + const Duration(milliseconds: 100),
      ),
    );
    await tester.pump(BombRoom.wrongLock);
    expect(find.byKey(const ValueKey('locked')), findsNothing);
    final next = table.engine.room!.puzzle!;
    await tester.tap(find.byKey(ValueKey('option-${next.answer}')));
    await pumpFrames(tester);
    expect(find.text('Riya has the bomb!'), findsOneWidget);
    expect(find.text('You passed it to Riya!'), findsOneWidget);
    expect(sounds.played, contains(GameSound.valid));
    await _waitFor(tester, () => riya.room?.holderId == riya.localPlayerId);
    expect(riya.room!.puzzle, isNotNull);

    // The fuse runs out on Riya: with 1 life she's out, and Sam wins.
    withClock(
      Clock.fixed(table.engine.fuseEnd!.add(const Duration(seconds: 1))),
      table.engine.refresh,
    );
    await pumpFrames(tester);
    expect(find.text('BOOM!'), findsOneWidget);
    expect(find.text('It went off on Riya!'), findsOneWidget);
    expect(find.text('Riya is out!'), findsOneWidget);
    expect(sounds.played, contains(GameSound.boom));

    withClock(Clock.fixed(DateTime(2100)), table.engine.refresh);
    await _waitFor(tester, () => currentRoute(tester) == AppRoutes.bombResults);
    await pumpFrames(tester);
    expect(find.text('You win!'), findsOneWidget);
    expect(find.textContaining('1 puzzle solved'), findsOneWidget);
    expect(find.textContaining('You'), findsWidgets);
    expect(buttonLabelled('New Game'), findsOneWidget);

    await tapAndSettle(tester, buttonLabelled('New Game'));
    await pumpFrames(tester);
    expect(currentRoute(tester), AppRoutes.bombPlay);
    expect(find.text('Bomb 1'), findsOneWidget);
    riya.dispose();
  });

  testWidgets('players who don\'t hold the bomb see who does', (tester) async {
    final table = _Table(seed: 9);
    await _open(tester, table);
    await _createRoom(tester, table);
    final riya = await table.friendJoins(tester, 'Riya');
    final ali = await table.friendJoins(tester, 'Ali');
    await _start(tester, table);

    await _passUntil(tester, table, riya.localPlayerId!);
    expect(find.text('Riya has the bomb!'), findsOneWidget);
    expect(find.byKey(const ValueKey('puzzle-prompt')), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Riya, has the bomb')), findsOneWidget);

    await tester.runAsync(table.service.leaveRoom);
    await tester.pumpAndSettle();
    riya.dispose();
    ali.dispose();
  });
}
