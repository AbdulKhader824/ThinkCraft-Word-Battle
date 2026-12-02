import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/charades_game.dart';
import 'package:thinkcraft_word_battle/services/charades_movies.dart';
import 'package:thinkcraft_word_battle/services/rules/charades_rules.dart';
import 'package:thinkcraft_word_battle/services/rules/rude_words.dart';

const _mango = CharadesTeam.mango;
const _coconut = CharadesTeam.coconut;

const _names = ['Sam', 'Riya', 'Ali', 'Mia'];
const _teams = [_mango, _coconut, _mango, _coconut];

/// Movies in order, so tests know what comes next.
String Function(MovieEra, Set<String>) _movies() {
  var next = 0;
  return (era, used) => 'Movie ${++next}';
}

CharadesGame _start({int rounds = 2, int seconds = 60, int seed = 1}) =>
    CharadesRules.start(
      _names,
      _teams,
      CharadesSettings(rounds: rounds, turnSeconds: seconds),
      Random(seed),
    );

/// Plays the current turn: reveal, act, then guessed after [after] seconds
/// (or not at all when null), then on to the next turn.
CharadesGame _playTurn(CharadesGame game, {int? after, bool next = true}) {
  final pick = _movies();
  var turn = CharadesRules.startActing(CharadesRules.reveal(game, pick));
  if (after == null) {
    turn = CharadesRules.giveUp(turn);
  } else {
    for (var second = 0; second < after; second++) {
      turn = CharadesRules.tick(turn);
    }
    turn = CharadesRules.gotIt(turn);
  }
  return next ? CharadesRules.next(turn) : turn;
}

void main() {
  group('teams', () {
    test('each team needs 2 players, 4 to 16 in all', () {
      expect(CharadesRules.teamProblem(4, _teams), isNull);
      expect(
        CharadesRules.teamProblem(3, [_mango, _mango, _coconut]),
        'Needs at least 4 players.',
      );
      expect(
        CharadesRules.teamProblem(4, [_mango, _mango, _mango, _coconut]),
        'Team Coconut needs at least 2 players.',
      );
      expect(
        CharadesRules.teamProblem(17, List.filled(17, _mango)),
        "That's the most players: 16.",
      );
      expect(
        () => CharadesRules.start(
          _names,
          [_mango, _mango, _mango, _coconut],
          CharadesSettings(),
          Random(1),
        ),
        throwsArgumentError,
      );
    });

    test('shuffling splits players evenly', () {
      for (var count = 4; count <= 16; count++) {
        final teams = CharadesRules.shuffleTeams(count, Random(count));
        final mangoes = teams.where((team) => team == _mango).length;
        expect((mangoes - (count - mangoes)).abs(), lessThanOrEqualTo(1));
        expect(CharadesRules.teamProblem(count, teams), isNull);
      }
    });
  });

  test('settings check their choices', () {
    expect(CharadesSettings().rounds, 3);
    expect(CharadesSettings().turnSeconds, 90);
    expect(CharadesSettings().era, MovieEra.mix);
    expect(() => CharadesSettings(rounds: 4), throwsArgumentError);
    expect(() => CharadesSettings(turnSeconds: 30), throwsArgumentError);
  });

  test('a turn: hand over, look, swap, act, then the points', () {
    var game = _start();
    expect(game.phase, CharadesPhase.handOver);
    expect(game.movie, isNull);
    expect(game.actingPlayer.team, game.firstTeam);

    final pick = _movies();
    game = CharadesRules.reveal(game, pick);
    expect(game.phase, CharadesPhase.peek);
    expect(game.movie, 'Movie 1');

    // Two swaps, then no more.
    game = CharadesRules.swap(game, pick);
    game = CharadesRules.swap(game, pick);
    expect(game.movie, 'Movie 3');
    expect(game.swapsLeft, 0);
    expect(CharadesRules.swap(game, pick).movie, 'Movie 3');
    expect(game.usedMovies, {'Movie 1', 'Movie 2', 'Movie 3'});

    // The clock only runs while acting.
    expect(CharadesRules.tick(game).secondsLeft, game.secondsLeft);
    game = CharadesRules.startActing(game);
    expect(game.phase, CharadesPhase.acting);
    expect(game.secondsLeft, 60);
    for (var second = 0; second < 15; second++) {
      game = CharadesRules.tick(game);
    }
    game = CharadesRules.gotIt(game);
    expect(game.phase, CharadesPhase.turnOver);
    expect(game.lastPoints, 3);
    expect(game.scoreOf(game.team), 3);
    expect(game.actingPlayer.points, 3);
    expect(game.actingPlayer.turns, 1);
  });

  test('quicker guesses score more: 3, then 2, then 1', () {
    expect(CharadesRules.pointsFor(90, 90), 3);
    expect(CharadesRules.pointsFor(61, 90), 3);
    expect(CharadesRules.pointsFor(60, 90), 2);
    expect(CharadesRules.pointsFor(31, 90), 2);
    expect(CharadesRules.pointsFor(30, 90), 1);
    expect(CharadesRules.pointsFor(1, 90), 1);
  });

  test("time running out or giving up scores nothing", () {
    var game = CharadesRules.startActing(
      CharadesRules.reveal(_start(), _movies()),
    );
    for (var second = 0; second < 60; second++) {
      game = CharadesRules.tick(game);
    }
    expect(game.phase, CharadesPhase.turnOver);
    expect(game.secondsLeft, 0);
    expect(game.lastPoints, 0);
    expect(game.actingPlayer.turns, 1);
    // Got it after time's up doesn't count.
    expect(CharadesRules.gotIt(game).lastPoints, 0);

    final givenUp = _playTurn(_start(), next: false);
    expect(givenUp.lastPoints, 0);
    expect(givenUp.scoreOf(givenUp.team), 0);
  });

  test('teams take turns, everyone in a team acts in turn, then the end', () {
    var game = _start(rounds: 2);
    final first = game.firstTeam;
    final actors = <String>[];
    final teams = <CharadesTeam>[];
    while (game.phase != CharadesPhase.finished) {
      actors.add(game.actingPlayer.name);
      teams.add(game.team);
      expect(game.isLastTurn, teams.length == 4);
      game = _playTurn(game, after: 1);
    }
    expect(teams, [first, first.other, first, first.other]);
    // Each team has 2 players, so both act once in 2 rounds.
    expect(actors.toSet(), _names.toSet());
    expect(game.scoreOf(_mango), 6);
    expect(game.scoreOf(_coconut), 6);
    expect(CharadesRules.winners(game), [_mango, _coconut]);
    expect(CharadesRules.bestActors(game), hasLength(4));
  });

  test('the winners and the Best Actor', () {
    var game = _start(rounds: 2, seed: 4);
    final first = game.firstTeam;
    // The first team guesses quickly, the other gives up, twice.
    game = _playTurn(game, after: 1);
    game = _playTurn(game);
    final star = game.actingPlayer.name;
    game = _playTurn(game, after: 50);
    game = _playTurn(game);
    expect(game.phase, CharadesPhase.finished);
    expect(game.scoreOf(first), 4);
    expect(CharadesRules.winners(game), [first]);
    expect(CharadesRules.bestActors(game).map((i) => game.players[i].name), [
      isNot(star),
    ]);
  });

  test('nobody wins when nobody scored; End game stops a turn', () {
    var game = _start();
    expect(CharadesRules.winners(game), isEmpty);
    expect(CharadesRules.bestActors(game), isEmpty);
    game = CharadesRules.startActing(CharadesRules.reveal(game, _movies()));
    game = CharadesRules.finish(game);
    expect(game.phase, CharadesPhase.finished);
    expect(CharadesRules.gotIt(game).phase, CharadesPhase.finished);
  });

  group('movies', () {
    test('plenty of them, none twice, all kid-safe', () {
      final all = [...CharadesMovies.classics, ...CharadesMovies.latest];
      expect(CharadesMovies.classics.length, greaterThanOrEqualTo(80));
      expect(CharadesMovies.latest.length, greaterThanOrEqualTo(80));
      expect(
        all.map((movie) => movie.toLowerCase()).toSet(),
        hasLength(all.length),
      );
      for (final movie in all) {
        expect(soundsRude(movie), isFalse, reason: movie);
        expect(movie.trim(), movie);
      }
    });

    test('picks come from the era and don\'t repeat until all are used', () {
      final random = Random(2);
      final used = <String>{};
      for (var i = 0; i < CharadesMovies.latest.length; i++) {
        final movie = CharadesMovies.pick(MovieEra.latest, used, random);
        expect(CharadesMovies.latest, contains(movie));
        expect(used.add(movie), isTrue);
      }
      // All used: they can come up again.
      expect(
        CharadesMovies.latest,
        contains(CharadesMovies.pick(MovieEra.latest, used, random)),
      );
      expect(
        CharadesMovies.classics,
        contains(CharadesMovies.pick(MovieEra.classic, {}, random)),
      );
    });

    test('word counts', () {
      expect(CharadesMovies.wordCount('Premam'), 1);
      expect(CharadesMovies.wordCount('Bangalore Days'), 2);
      expect(CharadesMovies.wordCount('Android Kunjappan Version 5.25'), 4);
    });
  });
}
