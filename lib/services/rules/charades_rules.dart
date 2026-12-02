import 'dart:math';

import '../../models/charades_game.dart';

/// Picks a movie that hasn't been used yet; the game gives it the era and
/// the movies used so far.
typedef MoviePicker = String Function(MovieEra era, Set<String> used);

/// The rules of Dumb Charades: teams, whose turn, the timer, points and
/// the end of the game. Every move returns a new [CharadesGame].
abstract final class CharadesRules {
  /// Starts a game. [teams] gives each player's team, in the order of
  /// [names]; each team needs at least 2 players. The first team is picked
  /// at random.
  static CharadesGame start(
    List<String> names,
    List<CharadesTeam> teams,
    CharadesSettings settings,
    Random random, {
    int avatarCount = 8,
  }) {
    final problem = teamProblem(names.length, teams);
    if (problem != null) throw ArgumentError(problem);
    final faces = List.generate(avatarCount, (index) => index)..shuffle(random);
    final game = CharadesGame(
      settings: settings,
      firstTeam: CharadesTeam.values[random.nextInt(2)],
      players: [
        for (final (index, name) in names.indexed)
          CharadesPlayer(
            name: name,
            avatarIndex: faces[index % faces.length],
            team: teams[index],
          ),
      ],
    );
    return _handOver(game, round: 1, secondTurn: false);
  }

  /// Why these players can't start, or null when they can.
  static String? teamProblem(int playerCount, List<CharadesTeam> teams) {
    if (teams.length != playerCount) return 'Every player needs a team.';
    if (playerCount < CharadesGame.minPlayers) {
      return 'Needs at least ${CharadesGame.minPlayers} players.';
    }
    if (playerCount > CharadesGame.maxPlayers) {
      return 'That\'s the most players: ${CharadesGame.maxPlayers}.';
    }
    for (final team in CharadesTeam.values) {
      if (teams.where((each) => each == team).length <
          CharadesGame.minTeamSize) {
        return '${team.label} needs at least ${CharadesGame.minTeamSize} '
            'players.';
      }
    }
    return null;
  }

  /// Splits players into two teams as evenly as possible, at random.
  static List<CharadesTeam> shuffleTeams(int playerCount, Random random) {
    final teams = [
      for (var index = 0; index < playerCount; index++)
        CharadesTeam.values[index % 2],
    ];
    return teams..shuffle(random);
  }

  /// The phone goes to the team's next actor: whoever has acted least,
  /// first in the list on a tie, so everyone gets a go in turn.
  static CharadesGame _handOver(
    CharadesGame game, {
    required int round,
    required bool secondTurn,
  }) {
    final next = game.copyWith(round: round, secondTurn: secondTurn);
    final members = next.membersOf(next.team);
    var actor = members.first;
    for (final index in members) {
      if (next.players[index].turns < next.players[actor].turns) {
        actor = index;
      }
    }
    return next.copyWith(
      phase: CharadesPhase.handOver,
      actor: actor,
      movie: () => null,
      swapsLeft: CharadesGame.maxSwaps,
      secondsLeft: game.settings.turnSeconds,
      lastPoints: 0,
    );
  }

  /// The actor has the phone: they see their movie.
  static CharadesGame reveal(CharadesGame game, MoviePicker pick) {
    if (game.phase != CharadesPhase.handOver) return game;
    final movie = pick(game.settings.era, game.usedMovies);
    return game.copyWith(
      phase: CharadesPhase.peek,
      movie: () => movie,
      usedMovies: {...game.usedMovies, movie},
    );
  }

  /// The actor doesn't know the movie: another, while swaps last.
  static CharadesGame swap(CharadesGame game, MoviePicker pick) {
    if (game.phase != CharadesPhase.peek || game.swapsLeft <= 0) return game;
    final movie = pick(game.settings.era, game.usedMovies);
    return game.copyWith(
      movie: () => movie,
      swapsLeft: game.swapsLeft - 1,
      usedMovies: {...game.usedMovies, movie},
    );
  }

  /// The timer starts.
  static CharadesGame startActing(CharadesGame game) {
    if (game.phase != CharadesPhase.peek) return game;
    return game.copyWith(
      phase: CharadesPhase.acting,
      secondsLeft: game.settings.turnSeconds,
    );
  }

  /// A second passes. At 0 the turn is over, with no points.
  static CharadesGame tick(CharadesGame game) {
    if (game.phase != CharadesPhase.acting) return game;
    final left = game.secondsLeft - 1;
    if (left <= 0) return _endTurn(game.copyWith(secondsLeft: 0), 0);
    return game.copyWith(secondsLeft: left);
  }

  /// The team guessed it: points for being quick.
  static CharadesGame gotIt(CharadesGame game) {
    if (game.phase != CharadesPhase.acting) return game;
    return _endTurn(
      game,
      pointsFor(game.secondsLeft, game.settings.turnSeconds),
    );
  }

  /// The actor gives up: no points.
  static CharadesGame giveUp(CharadesGame game) {
    if (game.phase != CharadesPhase.acting) return game;
    return _endTurn(game, 0);
  }

  /// Points for a guess with [secondsLeft] of [turnSeconds] to go: 3 in
  /// the first third of the time, 2 in the second, 1 in the last.
  static int pointsFor(int secondsLeft, int turnSeconds) {
    if (secondsLeft * 3 > turnSeconds * 2) return 3;
    if (secondsLeft * 3 > turnSeconds) return 2;
    return 1;
  }

  static CharadesGame _endTurn(CharadesGame game, int points) {
    final actor = game.actingPlayer;
    return game.copyWith(
      phase: CharadesPhase.turnOver,
      lastPoints: points,
      players: [
        for (final (index, player) in game.players.indexed)
          index == game.actor
              ? actor.copyWith(
                  turns: actor.turns + 1,
                  points: actor.points + points,
                )
              : player,
      ],
    );
  }

  /// On to the other team's turn, the next round, or the end.
  static CharadesGame next(CharadesGame game) {
    if (game.phase != CharadesPhase.turnOver) return game;
    if (!game.secondTurn) {
      return _handOver(game, round: game.round, secondTurn: true);
    }
    if (game.round >= game.settings.rounds) return finish(game);
    return _handOver(game, round: game.round + 1, secondTurn: false);
  }

  /// Ends the game now. A turn being acted doesn't count.
  static CharadesGame finish(CharadesGame game) =>
      game.copyWith(phase: CharadesPhase.finished, movie: () => null);

  /// The team or teams with the most points; none if nobody scored.
  static List<CharadesTeam> winners(CharadesGame game) {
    final best = CharadesTeam.values.map(game.scoreOf).fold(0, max);
    if (best == 0) return const [];
    return [
      for (final team in CharadesTeam.values)
        if (game.scoreOf(team) == best) team,
    ];
  }

  /// Best Actor: the most points won while acting. Ties share it; nobody
  /// gets it if nobody scored. By place in the game's players.
  static List<int> bestActors(CharadesGame game) {
    final best = game.players.map((player) => player.points).fold(0, max);
    if (best == 0) return const [];
    return [
      for (final (index, player) in game.players.indexed)
        if (player.points == best) index,
    ];
  }
}
