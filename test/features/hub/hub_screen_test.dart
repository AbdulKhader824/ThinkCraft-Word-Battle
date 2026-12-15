import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/core/widgets/game_button.dart';
import 'package:thinkcraft_word_battle/features/hub/game_catalog.dart';
import 'package:thinkcraft_word_battle/features/hub/one_phone_tab.dart';
import 'package:thinkcraft_word_battle/features/hub/party_room_tab.dart';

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

  testWidgets('opens on Party Room with the games to play together', (
    tester,
  ) async {
    await pumpGame(tester);
    await goToHome(tester);

    expect(find.text(PartyRoomTab.pitch), findsOneWidget);
    expect(buttonLabelled('Create Room'), findsOneWidget);
    for (final game in GameCatalog.partyGames) {
      await tester.scrollUntilVisible(
        gameTile(game.id),
        200,
        scrollable: find.byType(Scrollable).first,
      );
    }
    for (final game in GameCatalog.onePhoneGames) {
      expect(gameTile(game.id), findsNothing, reason: game.name);
    }
    // The ideas for later aren't on the hub.
    expect(find.text('Colour Rush'), findsNothing);
  });

  test('every hub game is in exactly one tab', () {
    expect({
      ...GameCatalog.partyGames,
      ...GameCatalog.onePhoneGames,
    }, GameCatalog.games.toSet());
    expect(GameCatalog.onePhoneGames.map((game) => game.id), [
      'truth_or_dare',
      'dumb_charades',
    ]);
  });

  testWidgets('tapping a game opens its start screen', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    await openGameTile(tester, 'pass_the_bomb');
    expect(currentRoute(tester), AppRoutes.bomb);
  });

  testWidgets('Create Room and Join say the Party Room is coming', (
    tester,
  ) async {
    await pumpGame(tester);
    await goToHome(tester);

    await tapAndSettle(tester, buttonLabelled('Create Room'));
    expect(find.text(PartyRoomTab.comingSoon), findsOneWidget);

    // A wrong code is explained under the box, a good one is accepted.
    await tester.enterText(find.byKey(const ValueKey('party-code')), 'AB');
    await tapAndSettle(tester, buttonLabelled('Join'));
    expect(find.text('Room codes have 6 characters.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('party-code')), 'xyz789');
    await tapAndSettle(tester, buttonLabelled('Join'));
    expect(find.text('XYZ789'), findsOneWidget);
    expect(find.text('Room codes have 6 characters.'), findsNothing);
    expect(find.text(PartyRoomTab.comingSoon), findsOneWidget);
  });

  testWidgets('Practice opens Word Battle with bots', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    await tapAndSettle(tester, find.text('Practice Word Battle with bots'));
    expect(currentRoute(tester), AppRoutes.createRoom);
  });

  testWidgets('the One Phone tab lists the pass-around games, and Back '
      'returns to Party Room', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);

    await tester.tap(find.text('One Phone').last);
    await tester.pumpAndSettle();
    expect(find.text(OnePhoneTab.pitch), findsOneWidget);
    await openGameTile(tester, 'truth_or_dare');
    expect(currentRoute(tester), AppRoutes.truthOrDare);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(currentRoute(tester), AppRoutes.home);
    expect(find.text(OnePhoneTab.pitch), findsOneWidget);

    // Back from One Phone goes to Party Room, not out of the app.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(currentRoute(tester), AppRoutes.home);
    expect(find.text(PartyRoomTab.pitch), findsOneWidget);
  });

  for (final (size, textScale) in [
    (const Size(360, 640), 1.0),
    (const Size(360, 640), 1.6),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('both tabs fit ($size, text $textScale)', (tester) async {
      await pumpGame(tester, size: size, textScale: textScale);
      await goToHome(tester);
      await tester.scrollUntilVisible(
        gameTile(GameCatalog.partyGames.last.id),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('One Phone').last);
      await tester.pumpAndSettle();
      expect(gameTile('dumb_charades'), findsOneWidget);
    });
  }
}
