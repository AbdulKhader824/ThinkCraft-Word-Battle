import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/app.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/models/charades_game.dart';
import 'package:thinkcraft_word_battle/services/charades_movies.dart';
import 'package:thinkcraft_word_battle/services/charades_providers.dart';
import 'package:thinkcraft_word_battle/services/sound_service.dart';

import '../../fakes.dart';
import '../../helpers.dart';

CharadesGame? _game(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ThinkCraftApp)))
        .read(charadesProvider);

Future<void> _addPlayer(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextFormField).first, name);
  await tapAndSettle(tester, find.byKey(const ValueKey('add-player')));
}

/// Opens Dumb Charades and adds [names] on the teams screen.
Future<void> _setUp(
  WidgetTester tester,
  List<String> names, {
  FakeSoundPlayer? sounds,
}) async {
  await pumpGame(tester, sounds: sounds);
  await goToHome(tester);
  await openRoute(tester, AppRoutes.charades);
  await tapAndSettle(tester, buttonLabelled('Play'));
  for (final name in names) {
    await _addPlayer(tester, name);
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tapAndSettle(tester, finder);
}

void main() {
  testWidgets('the hub card opens Dumb Charades', (tester) async {
    await pumpGame(tester);
    await goToHome(tester);
    await openRoute(tester, AppRoutes.charades);

    expect(find.text('Dumb Charades'), findsOneWidget);
    expect(
      find.text('Act out Malayalam movie titles before time runs out.'),
      findsOneWidget,
    );
    await tapAndSettle(tester, buttonLabelled('How to Play'));
    expect(find.text('Act it out. No talking!'), findsOneWidget);
  });

  testWidgets('players join the smaller team, can switch, and Start needs '
      '2 in each team', (tester) async {
    await _setUp(tester, ['Sam', 'Riya', 'Ali']);
    // Sam and Ali in Mango, Riya in Coconut.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('team-coconut')),
        matching: find.byKey(const ValueKey('player-Riya')),
      ),
      findsOneWidget,
    );
    expect(find.text('Needs at least 4 players.'), findsOneWidget);

    await _addPlayer(tester, 'Mia');
    expect(find.byKey(const ValueKey('team-problem')), findsNothing);

    // Moving Riya leaves Coconut short.
    await _tap(tester, find.byKey(const ValueKey('player-Riya')));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('team-mango')),
        matching: find.byKey(const ValueKey('player-Riya')),
      ),
      findsOneWidget,
    );
    expect(find.text('Team Coconut needs at least 2 players.'), findsOneWidget);

    await _tap(tester, find.byKey(const ValueKey('shuffle-teams')));
    expect(find.byKey(const ValueKey('team-problem')), findsNothing);
  });

  testWidgets('a game: hand over, swap, act, Got it!, then results', (
    tester,
  ) async {
    final sounds = FakeSoundPlayer();
    await _setUp(tester, ['Sam', 'Riya', 'Ali', 'Mia'], sounds: sounds);
    await _tap(tester, find.byKey(const ValueKey('round-count-2')));
    await _tap(tester, find.byKey(const ValueKey('turn-seconds-60')));
    await _tap(tester, find.byKey(const ValueKey('era-latest')));
    await _tap(tester, buttonLabelled('Start'));

    expect(currentRoute(tester), AppRoutes.charadesPlay);
    var game = _game(tester)!;
    final actor = game.actingPlayer.name;
    expect(find.text('Pass the phone to $actor'), findsOneWidget);
    expect(find.byKey(const ValueKey('movie')), findsNothing);

    // Only the actor looks: a movie from the new hits.
    await tapAndSettle(tester, buttonLabelled("I'm $actor: show me"));
    game = _game(tester)!;
    expect(CharadesMovies.latest, contains(game.movie));
    expect(find.text(game.movie!), findsOneWidget);
    expect(find.byKey(const ValueKey('word-count')), findsOneWidget);

    await tapAndSettle(tester, find.byKey(const ValueKey('swap')));
    expect(find.text("Don't know it? Swap (1 left)"), findsOneWidget);
    final movie = _game(tester)!.movie!;

    // Acting: the movie is hidden until held, and the clock runs.
    await tapAndSettle(tester, buttonLabelled('Start acting!'));
    expect(find.byKey(const ValueKey('movie')), findsNothing);
    expect(find.text('60'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('55'), findsOneWidget);

    final hold = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('hold-to-see'))),
    );
    await tester.pump();
    expect(find.text(movie), findsOneWidget);
    await hold.up();
    await tester.pump();
    expect(find.byKey(const ValueKey('movie')), findsNothing);

    await tapAndSettle(tester, buttonLabelled('Got it!'));
    expect(find.text('Got it in 5s!'), findsOneWidget);
    expect(find.text(movie), findsOneWidget);
    expect(sounds.played, contains(GameSound.valid));
    game = _game(tester)!;
    expect(game.scoreOf(game.team), 3);

    // The other team: time runs out.
    await tapAndSettle(
      tester,
      buttonLabelled('Next: ${game.team.other.label}'),
    );
    final second = _game(tester)!.actingPlayer.name;
    await tapAndSettle(tester, buttonLabelled("I'm $second: show me"));
    await tapAndSettle(tester, buttonLabelled('Start acting!'));
    await tester.pump(const Duration(seconds: 55));
    expect(sounds.played, contains(GameSound.tick));
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text("Time's up!"), findsOneWidget);
    expect(sounds.played, contains(GameSound.invalid));

    // Round 2, then results.
    for (var turn = 0; turn < 2; turn++) {
      final up = _game(tester)!.team.other.label;
      await tapAndSettle(tester, buttonLabelled('Next: $up'));
      final name = _game(tester)!.actingPlayer.name;
      await tapAndSettle(tester, buttonLabelled("I'm $name: show me"));
      await tapAndSettle(tester, buttonLabelled('Start acting!'));
      await tapAndSettle(tester, buttonLabelled('Give up'));
      expect(find.text('Given up'), findsOneWidget);
    }
    await tapAndSettle(tester, buttonLabelled('See results'));
    expect(currentRoute(tester), AppRoutes.charadesResults);
    final winner = _game(tester)!.firstTeam;
    expect(find.text('${winner.emoji} ${winner.label} wins!'), findsOneWidget);
    expect(find.byKey(const ValueKey('best-actor')), findsOneWidget);
    expect(find.text(actor), findsWidgets);

    await tapAndSettle(tester, buttonLabelled('Play Again'));
    expect(currentRoute(tester), AppRoutes.charadesPlay);
    expect(_game(tester)!.round, 1);
    expect(_game(tester)!.players, hasLength(4));
  });

  testWidgets('End game asks first, then shows results', (tester) async {
    await _setUp(tester, ['Sam', 'Riya', 'Ali', 'Mia']);
    await _tap(tester, buttonLabelled('Start'));
    await tapAndSettle(tester, find.byTooltip('End game'));
    await tapAndSettle(tester, buttonLabelled('End Game'));
    expect(currentRoute(tester), AppRoutes.charadesResults);
    expect(find.text('Game over!'), findsOneWidget);

    await tapAndSettle(tester, buttonLabelled('Return Home'));
    expect(_game(tester), isNull);
  });
}
