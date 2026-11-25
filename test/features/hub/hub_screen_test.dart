import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/features/hub/game_catalog.dart';
import 'package:thinkcraft_word_battle/services/sound_service.dart';

import '../../fakes.dart';
import '../../helpers.dart';

void main() {
  group('game catalog', () {
    test('the hub has 7 games; 8 more ideas wait for later; ids unique', () {
      final all = [...GameCatalog.games, ...GameCatalog.later];
      expect(GameCatalog.games, hasLength(7));
      expect(GameCatalog.later, hasLength(8));
      expect(all.map((game) => game.id).toSet(), hasLength(15));
      expect(GameCatalog.later.where((game) => game.isPlayable), isEmpty);
    });

    test('after the playable games, Pass the Bomb and Dumb Charades are '
        'coming soon', () {
      final soon = GameCatalog.games.where((game) => !game.isPlayable);
      expect(soon.map((game) => game.id), ['pass_the_bomb', 'dumb_charades']);
      expect(GameCatalog.games.skip(5), soon);
    });

    test('Word Battle comes first, then Guess the Drawing; The Impostor is '
        'playable too', () {
      expect(GameCatalog.games.first.name, 'Word Battle');
      expect(
        GameCatalog.games.where((game) => game.isPlayable).map((g) => g.id),
        [
          'word_battle',
          'guess_the_drawing',
          'the_impostor',
          'most_likely_to',
          'truth_or_dare',
        ],
      );
    });

    test('every game has a bundled picture', () {
      for (final game in [...GameCatalog.games, ...GameCatalog.later]) {
        expect(File(game.picture).existsSync(), isTrue, reason: game.picture);
      }
    });
  });

  testWidgets('starts on Word Battle, ready to play', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    expect(find.text('Word Battle'), findsOneWidget);
    expect(buttonLabelled('Play'), findsOneWidget);
    expect(find.text('Every player uses their phone'), findsOneWidget);
  });

  testWidgets('swiping shows a game that is coming soon', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    // Guess the Drawing is next and playable; after the five playable
    // games, Pass the Bomb is coming soon.
    await tester.drag(find.byType(PageView), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Guess the Drawing'), findsOneWidget);
    expect(buttonLabelled('Play'), findsOneWidget);

    for (var swipe = 0; swipe < 4; swipe++) {
      await tester.drag(find.byType(PageView), const Offset(-200, 0));
      await tester.pumpAndSettle();
    }
    expect(find.text('Pass the Bomb'), findsOneWidget);
    expect(buttonLabelled('Play'), findsNothing);
    // The ideas for later aren't on the hub.
    expect(find.text('Colour Rush'), findsNothing);

    final soon = tester.widget<InkWell>(buttonLabelled('Coming soon'));
    expect(soon.onTap, isNull, reason: 'Coming soon games cannot start');
  });

  testWidgets('each game that slides in plays a flick', (tester) async {
    final sounds = FakeSoundPlayer();
    await pumpGame(tester, sounds: sounds);
    await goToHome(tester);

    await tester.drag(find.byType(PageView), const Offset(-200, 0));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(200, 0));
    await tester.pumpAndSettle();

    expect(sounds.played, [GameSound.swipe, GameSound.swipe]);
  });

  testWidgets('tapping the middle card plays it', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    await tester.tap(find.bySemanticsLabel('Word Battle').first);
    await tester.pumpAndSettle();

    expect(currentRoute(tester), AppRoutes.wordBattle);
  });

  testWidgets('one-phone games say so', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    final truthOrDare = GameCatalog.games.indexWhere(
      (game) => game.id == 'truth_or_dare',
    );
    for (var swipe = 0; swipe < truthOrDare; swipe++) {
      await tester.drag(find.byType(PageView), const Offset(-200, 0));
      await tester.pumpAndSettle();
    }

    expect(find.text('Truth or Dare'), findsOneWidget);
    expect(find.text('Just one phone needed'), findsOneWidget);
  });
}
