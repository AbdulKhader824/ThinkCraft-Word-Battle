import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/models/drawing_room.dart';
import 'package:thinkcraft_word_battle/services/drawing/app_drawing_service.dart';
import 'package:thinkcraft_word_battle/services/drawing/drawing_client.dart';
import 'package:thinkcraft_word_battle/services/drawing/drawing_engine.dart';
import 'package:thinkcraft_word_battle/services/drawing/drawing_host.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';

import '../../fakes.dart';
import '../../helpers.dart';

/// A drawing service on a pretend network, with a guest phone that can
/// join it.
class _Table {
  _Table() {
    service = AppDrawingService(
      engine: engine,
      finder: finder,
      beacon: beacon,
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
    );
  }

  final engine = DrawingEngine(random: Random(3));
  final server = MemoryServer();
  final finder = FakeRoomFinder();
  final beacon = FakeRoomBeacon();
  late final AppDrawingService service;

  /// A friend's phone joins and gets ready.
  Future<DrawingClient> friendJoins(WidgetTester tester, String name) async {
    final guest = DrawingClient(connect: server.connect);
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

Future<void> _openDrawing(WidgetTester tester, _Table table) async {
  await pumpGame(tester, drawing: table.service);
  await goToHome(tester);
}

/// Opens a room on this phone. Games start inside a Party Room, which
/// skips the game's own lobby, so the tests open one directly.
Future<void> _createRoom(
  WidgetTester tester,
  _Table table, {
  int rounds = 2,
}) async {
  await tester.runAsync(
    () => table.service.createRoom(
      playerName: 'Sam',
      avatarIndex: 1,
      capacity: 4,
      settings: DrawingSettings(rounds: rounds),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a guest sees blanks, guesses, and is told they got it', (
    tester,
  ) async {
    // A friend's phone hosts; this phone joins it.
    final hostEngine = DrawingEngine(random: Random(5))
      ..createRoom(
        hostName: 'Meera',
        avatarIndex: 2,
        capacity: 4,
        settings: DrawingSettings(rounds: 1),
      );
    final table = _Table();
    DrawingHost(engine: hostEngine, server: table.server).start();
    await _openDrawing(tester, table);
    // The host's phone runs on the test's clock, so the join finishes as
    // the test pumps.
    unawaited(
      table.service.joinRoom(
        playerName: 'Sam',
        roomCode: hostEngine.room!.code,
        hostAddress: '10.0.0.9',
      ),
    );
    await _waitFor(tester, () => table.service.room != null);
    unawaited(table.service.setReady(true));
    await _waitFor(tester, () => hostEngine.room!.canStart);
    hostEngine
      ..startGame(DrawingEngine.hostId)
      ..chooseWord(DrawingEngine.hostId, 0);
    await _waitFor(
      tester,
      () => find.text('Meera is drawing').evaluate().isNotEmpty,
    );
    expect(currentRoute(tester), AppRoutes.drawingPlay);
    expect(find.text('Meera is drawing'), findsOneWidget);
    final word = hostEngine.currentWord!;
    expect(find.textContaining('Guess the word'), findsOneWidget);
    expect(find.text(word.toUpperCase()), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('guess-field')), word);
    await tester.tap(find.byKey(const ValueKey('guess-send')));
    await _waitFor(
      tester,
      () => find.text('The word was').evaluate().isNotEmpty,
    );
    expect(find.text('The word was'), findsOneWidget);
    expect(find.text(word.toUpperCase()), findsOneWidget);

    // The host leaves, which closes the room and sends this phone home.
    hostEngine.close();
    await _waitFor(tester, () => currentRoute(tester) == AppRoutes.home);
    expect(currentRoute(tester), AppRoutes.home);
    // A dropped connection waits 2 seconds before trying again, then sees
    // the room has closed and stops.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('a whole turn: create, a friend joins, draw, they guess', (
    tester,
  ) async {
    final table = _Table();
    await _openDrawing(tester, table);
    await _createRoom(tester, table, rounds: 1);
    final riya = await table.friendJoins(tester, 'Riya');
    await tester.runAsync(table.service.startGame);
    await pumpFrames(tester);
    expect(currentRoute(tester), AppRoutes.drawingPlay);
    expect(find.text('Pick a word to draw'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('word-choice-0')));
    await pumpFrames(tester);
    final word = table.engine.currentWord!;
    expect(find.text('Draw this!'), findsOneWidget);
    expect(find.text(word.toUpperCase()), findsOneWidget);
    expect(find.byKey(const ValueKey('tool-undo')), findsOneWidget);

    // Draw a line with a finger.
    final paper = find.bySemanticsLabel(
      'Drawing paper. Draw with your finger.',
    );
    await tester.drag(paper, const Offset(80, 40));
    await pumpFrames(tester);
    expect(table.engine.sketch.strokes, hasLength(1));

    await riya.guess(word);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await pumpFrames(tester);
    expect(table.engine.room!.phase, DrawingPhase.turnResult);
    expect(find.text('Everyone got it!'), findsOneWidget);
    expect(find.text('The word was'), findsOneWidget);
    riya.dispose();
  });
}
