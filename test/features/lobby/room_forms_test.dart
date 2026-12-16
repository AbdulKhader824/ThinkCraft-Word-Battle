import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/game_settings.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/services/game_service.dart';

import '../../fakes.dart';
import '../../helpers.dart';

final _fields = find.byType(TextFormField);

String _fieldText(WidgetTester tester, int index) {
  return tester.widget<TextFormField>(_fields.at(index)).controller!.text;
}

GameService _service(WidgetTester tester) => gameService(tester);

void main() {
  group('Practice', () {
    Future<void> openCreateRoom(WidgetTester tester) async {
      await pumpGame(tester);
      await goToPractice(tester);
    }

    testWidgets('answers are checked with smart check by default', (
      tester,
    ) async {
      final service = FakeGameService(null);
      await pumpGame(tester, service: service);
      await goToPractice(tester);

      expect(find.text('How are answers checked?'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Sam');
      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      expect(service.createdWith!.answerCheck, AnswerCheck.smart);
    });

    testWidgets('the host can choose how answers are checked', (tester) async {
      final service = FakeGameService(null);
      await pumpGame(tester, service: service);
      await goToPractice(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Sam');
      final auto = find.byKey(const ValueKey('check-auto'));
      await tester.ensureVisible(auto);
      await tester.pumpAndSettle();
      await tapAndSettle(tester, auto);
      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      expect(service.createdWith!.answerCheck, AnswerCheck.auto);
    });

    testWidgets('practice asks how smart the bots are, Medium first', (
      tester,
    ) async {
      final service = FakeGameService(null);
      await pumpGame(tester, service: service);
      await goToPractice(tester);

      expect(find.text('How smart are the bots?'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Sam');
      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      expect(service.createdWith!.botLevel, BotLevel.medium);
    });

    testWidgets('the host can choose hard bots', (tester) async {
      final service = FakeGameService(null);
      await pumpGame(tester, service: service);
      await goToPractice(tester);

      await tester.enterText(find.byType(TextFormField).first, 'Sam');
      final hard = find.byKey(const ValueKey('bot-level-hard'));
      await tester.ensureVisible(hard);
      await tester.pumpAndSettle();
      await tapAndSettle(tester, hard);
      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      expect(service.createdWith!.botLevel, BotLevel.hard);
    });

    testWidgets('the Start Practice button is on screen without scrolling', (
      tester,
    ) async {
      await openCreateRoom(tester);
      final button = tester.getRect(buttonLabelled('Start Practice'));
      expect(button.bottom, lessThanOrEqualTo(800));
      expect(button.top, greaterThan(600));
      // The form scrolls under it, and the button stays put.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      expect(tester.getRect(buttonLabelled('Start Practice')), button);
    });

    testWidgets('starts on practice, with the practice note', (tester) async {
      await openCreateRoom(tester);
      expect(find.textContaining('Practice:'), findsOneWidget);
      expect(find.text('How many players?'), findsOneWidget);
    });

    testWidgets('an empty name shows an error and creates nothing', (
      tester,
    ) async {
      await openCreateRoom(tester);

      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      expect(find.text('Type your name to play.'), findsOneWidget);
      expect(_service(tester).room, isNull);
    });

    testWidgets('a valid form creates the room and opens the Lobby', (
      tester,
    ) async {
      await openCreateRoom(tester);

      await tester.enterText(_fields.first, '  Sam  ');
      await tapAndSettle(tester, find.byKey(const ValueKey('player-count-6')));
      await tapAndSettle(tester, buttonLabelled('Start Practice'));

      final room = _service(tester).room!;
      expect(room.host.name, 'Sam');
      expect(room.players, hasLength(6));
      expect(currentRoute(tester), AppRoutes.lobby);
    });

    testWidgets('offers exactly 2 to 8 players', (tester) async {
      await openCreateRoom(tester);

      expect(find.byKey(const ValueKey('player-count-1')), findsNothing);
      for (var count = 2; count <= 8; count++) {
        expect(find.byKey(ValueKey('player-count-$count')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('player-count-9')), findsNothing);
    });

    testWidgets('limits names to 12 characters', (tester) async {
      await openCreateRoom(tester);

      await tester.enterText(_fields.first, 'ABCDEFGHIJKLMNOP');
      await tester.pump();

      expect(_fieldText(tester, 0), 'ABCDEFGHIJKL');
    });
  });
}
