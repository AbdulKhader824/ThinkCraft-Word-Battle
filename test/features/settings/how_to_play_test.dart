import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';

import '../../helpers.dart';

void main() {
  Future<void> openHowToPlay(WidgetTester tester) async {
    await pumpGame(tester);
    await goToWordBattle(tester);
    await tapAndSettle(tester, buttonLabelled('How to Play'));
  }

  testWidgets('Word Battle opens How to Play, and Back returns', (
    tester,
  ) async {
    await openHowToPlay(tester);
    expect(currentRoute(tester), AppRoutes.howToPlay);

    await tapAndSettle(tester, find.byTooltip('Back'));
    expect(currentRoute(tester), AppRoutes.wordBattle);
  });

  testWidgets('shows the five steps as pictures with a few words', (
    tester,
  ) async {
    await openHowToPlay(tester);

    for (final step in [
      'Make or join a room',
      'Get a letter',
      'A word for each category',
      'Vote: correct or not?',
      'Score points',
    ]) {
      expect(find.text(step), findsOneWidget);
    }
  });

  testWidgets('charts the real scoring rules', (tester) async {
    await openHowToPlay(tester);

    for (final (label, points) in [
      ('Only you thought of it', '10'),
      ('Shared with 1 friend', '5 each'),
      ('Wrong or empty', '0'),
      ('Voted with most players', '+1'),
      ('Voted against them', '-1'),
    ]) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(of: row.first, matching: find.text(points)),
        findsOneWidget,
        reason: label,
      );
    }
  });

  testWidgets('the full rules in words are folded away until asked for', (
    tester,
  ) async {
    await openHowToPlay(tester);
    final scoring = find.textContaining('Only you thought of it: 10 points');
    expect(scoring, findsNothing);

    await tapAndSettle(tester, buttonLabelled('Full rules'));
    expect(scoring, findsOneWidget);
    expect(find.textContaining('90 seconds'), findsOneWidget);

    await tapAndSettle(tester, buttonLabelled('Hide full rules'));
    expect(scoring, findsNothing);
  });

  testWidgets('every How to Play fits a small phone with big text', (
    tester,
  ) async {
    for (final route in [
      AppRoutes.howToPlay,
      AppRoutes.drawingHowToPlay,
      AppRoutes.impostorHowToPlay,
      AppRoutes.mostLikelyHowToPlay,
      AppRoutes.truthOrDareHowToPlay,
      AppRoutes.bombHowToPlay,
      AppRoutes.charadesHowToPlay,
    ]) {
      await pumpGame(tester, size: const Size(320, 640), textScale: 1.6);
      await goToHome(tester);
      await openRoute(tester, route);
      // An overflow anywhere fails the test.
      await tapAndSettle(tester, buttonLabelled('Full rules'));
      expect(buttonLabelled('Hide full rules'), findsOneWidget, reason: route);
    }
  });
}
