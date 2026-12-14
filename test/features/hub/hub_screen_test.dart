import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/core/widgets/game_button.dart';
import 'package:thinkcraft_word_battle/features/hub/game_catalog.dart';
import 'package:thinkcraft_word_battle/features/hub/party_room_tab.dart';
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

    test('every game on the hub is playable', () {
      expect(GameCatalog.games.where((game) => !game.isPlayable), isEmpty);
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
          'pass_the_bomb',
          'dumb_charades',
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

  for (final (width, textScale) in [(360.0, 1.0), (412.0, 1.0), (360.0, 1.6)]) {
    testWidgets('Play stays put while swiping ($width wide, text $textScale)', (
      tester,
    ) async {
      await pumpGame(tester, size: Size(width, 850), textScale: textScale);
      await goToHome(tester);

      final play = tester.getRect(buttonLabelled('Play'));
      for (final game in GameCatalog.games.skip(1)) {
        await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
        await tester.pumpAndSettle();
        expect(find.text(game.tagline), findsOneWidget);
        expect(tester.getRect(buttonLabelled('Play')), play, reason: game.name);
      }
    });
  }

  testWidgets('every game start screen puts its name and buttons in the '
      'same place', (tester) async {
    Rect? title;
    Rect? howToPlay;
    for (final game in GameCatalog.games) {
      await pumpGame(tester);
      await goToHome(tester);
      await openRoute(tester, game.route!);

      final name = tester.getRect(find.text(game.name).last);
      final howTo = tester.getRect(buttonLabelled('How to Play'));
      title ??= name;
      howToPlay ??= howTo;
      expect(name.top, title.top, reason: game.name);
      expect(howTo, howToPlay, reason: game.name);
    }
  });

  for (final (size, textScale) in [
    (const Size(360, 640), 1.0),
    (const Size(412, 915), 1.0),
    (const Size(360, 800), 1.6),
    (const Size(360, 640), 1.6),
  ]) {
    testWidgets('start screens fill the space without a gap '
        '($size, text $textScale)', (tester) async {
      for (final game in GameCatalog.games) {
        await pumpGame(tester, size: size, textScale: textScale);
        await goToHome(tester);
        await openRoute(tester, game.route!);

        // The picture grows to fill the room, so the facts sit just above
        // the buttons, whatever the phone. A layout overflow would fail
        // the test too.
        final words = find.byType(Wrap).last;
        final scroll = tester
            .state<ScrollableState>(
              find.ancestor(of: words, matching: find.byType(Scrollable)),
            )
            .position;
        if (size.height < 700 && textScale > 1) {
          // Too little room for it all: the middle scrolls instead.
          expect(scroll.maxScrollExtent, greaterThan(0), reason: game.name);
          continue;
        }
        expect(scroll.maxScrollExtent, 0, reason: game.name);
        final gap =
            tester.getRect(find.byType(GameButton).first).top -
            tester.getRect(words).bottom;
        expect(gap, lessThan(60), reason: game.name);
        expect(gap, greaterThanOrEqualTo(0), reason: game.name);
      }
    });
  }

  testWidgets('swiping goes through the games to Dumb Charades', (
    tester,
  ) async {
    await pumpGame(tester);
    await goToHome(tester);

    // Guess the Drawing is next, and Dumb Charades is last.
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Guess the Drawing'), findsOneWidget);
    expect(buttonLabelled('Play'), findsOneWidget);

    for (var swipe = 0; swipe < 5; swipe++) {
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
    }
    expect(find.text('Dumb Charades'), findsOneWidget);
    expect(buttonLabelled('Play'), findsOneWidget);
    // The ideas for later aren't on the hub.
    expect(find.text('Colour Rush'), findsNothing);
  });

  testWidgets('each game that slides in plays a flick', (tester) async {
    final sounds = FakeSoundPlayer();
    await pumpGame(tester, sounds: sounds);
    await goToHome(tester);

    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1000);
    await tester.pumpAndSettle();

    expect(sounds.played, [GameSound.swipe, GameSound.swipe]);
  });

  testWidgets('tapping the card plays it', (tester) async {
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
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await tester.pumpAndSettle();
    }

    expect(find.text('Truth or Dare'), findsOneWidget);
    expect(find.text('Just one phone needed'), findsOneWidget);
  });

  testWidgets('the Party Room tab opens, and Games or Back return', (
    tester,
  ) async {
    await pumpGame(tester);
    await goToHome(tester);

    await tester.tap(find.text('Party Room'));
    await tester.pumpAndSettle();
    expect(find.text(PartyRoomTab.comingSoon), findsOneWidget);
    expect(buttonLabelled('Play'), findsNothing);

    await tester.tap(find.text('Games'));
    await tester.pumpAndSettle();
    expect(buttonLabelled('Play'), findsOneWidget);

    // Back from Party Room goes to Games, not out of the app.
    await tester.tap(find.text('Party Room'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(buttonLabelled('Play'), findsOneWidget);
    expect(currentRoute(tester), AppRoutes.home);
  });
}
