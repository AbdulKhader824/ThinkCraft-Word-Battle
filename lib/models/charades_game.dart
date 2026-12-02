// Dumb Charades, played on one phone passed between two teams.

/// The two teams.
enum CharadesTeam {
  mango('Team Mango', '🥭'),
  coconut('Team Coconut', '🥥');

  const CharadesTeam(this.label, this.emoji);

  final String label;
  final String emoji;

  CharadesTeam get other =>
      this == CharadesTeam.mango ? CharadesTeam.coconut : CharadesTeam.mango;
}

/// Which movies come up.
enum MovieEra {
  mix('Mix', 'Old favourites and new hits'),
  classic('Old favourites', 'Movies from before 2008'),
  latest('New hits', 'Movies from 2008 on');

  const MovieEra(this.label, this.detail);

  final String label;
  final String detail;
}

/// The stages of a turn.
enum CharadesPhase {
  /// The phone goes to the next actor, with the movie hidden.
  handOver,

  /// Only the actor looks: the movie, which they can swap if they don't
  /// know it. The timer hasn't started.
  peek,

  /// The actor acts it out while the timer runs.
  acting,

  /// Guessed, given up or out of time: the movie and the points.
  turnOver,

  /// The game is over.
  finished,
}

/// The group's choices before playing.
class CharadesSettings {
  CharadesSettings({
    this.rounds = defaultRounds,
    this.turnSeconds = defaultTurnSeconds,
    this.era = MovieEra.mix,
  }) {
    if (!roundOptions.contains(rounds)) {
      throw ArgumentError.value(rounds, 'rounds', 'Not an option.');
    }
    if (!turnSecondsOptions.contains(turnSeconds)) {
      throw ArgumentError.value(turnSeconds, 'turnSeconds', 'Not an option.');
    }
  }

  /// In a round, each team has one turn.
  static const roundOptions = [2, 3, 5];
  static const defaultRounds = 3;

  /// How long the actor has to get their team to guess.
  static const turnSecondsOptions = [60, 90, 120];
  static const defaultTurnSeconds = 90;

  final int rounds;
  final int turnSeconds;
  final MovieEra era;
}

/// One player, their team and how their acting went.
class CharadesPlayer {
  const CharadesPlayer({
    required this.name,
    required this.avatarIndex,
    required this.team,
    this.turns = 0,
    this.points = 0,
  });

  final String name;
  final int avatarIndex;
  final CharadesTeam team;

  /// Turns acted.
  final int turns;

  /// Points their team won while they acted.
  final int points;

  CharadesPlayer copyWith({int? turns, int? points}) => CharadesPlayer(
    name: name,
    avatarIndex: avatarIndex,
    team: team,
    turns: turns ?? this.turns,
    points: points ?? this.points,
  );
}

/// A game of Dumb Charades.
class CharadesGame {
  CharadesGame({
    required List<CharadesPlayer> players,
    required this.settings,
    required this.firstTeam,
    this.phase = CharadesPhase.handOver,
    this.round = 1,
    this.secondTurn = false,
    this.actor = 0,
    this.movie,
    this.swapsLeft = maxSwaps,
    this.secondsLeft = 0,
    this.lastPoints = 0,
    Set<String> usedMovies = const {},
  }) : players = List.unmodifiable(players),
       usedMovies = Set.unmodifiable(usedMovies);

  final List<CharadesPlayer> players;
  final CharadesSettings settings;

  /// The team that acts first in every round.
  final CharadesTeam firstTeam;

  final CharadesPhase phase;

  /// The round being played, from 1.
  final int round;

  /// False for the first team's turn in the round, true for the second's.
  final bool secondTurn;

  /// Who is acting, by place in [players].
  final int actor;

  /// The movie being acted, once the actor has looked.
  final String? movie;

  /// Swaps the actor has left this turn, for a movie they don't know.
  final int swapsLeft;

  /// Time left to act, in seconds.
  final int secondsLeft;

  /// What the last turn won: 0 when it wasn't guessed.
  final int lastPoints;

  /// Movies already used, so they don't come up again.
  final Set<String> usedMovies;

  static const minPlayers = 4;
  static const maxPlayers = 16;

  /// Each team needs someone to act and someone to guess.
  static const minTeamSize = 2;

  /// Swaps each turn, before the timer starts.
  static const maxSwaps = 2;

  /// The ticking that warns time is nearly up.
  static const hurrySeconds = 10;

  CharadesTeam get team => secondTurn ? firstTeam.other : firstTeam;

  CharadesPlayer get actingPlayer => players[actor];

  /// Whether this is the last turn of the game.
  bool get isLastTurn => secondTurn && round >= settings.rounds;

  /// A team's players, by place in [players].
  List<int> membersOf(CharadesTeam team) => [
    for (final (index, player) in players.indexed)
      if (player.team == team) index,
  ];

  /// A team's points: everything its actors won.
  int scoreOf(CharadesTeam team) => players
      .where((player) => player.team == team)
      .fold(0, (sum, player) => sum + player.points);

  CharadesGame copyWith({
    List<CharadesPlayer>? players,
    CharadesPhase? phase,
    int? round,
    bool? secondTurn,
    int? actor,
    String? Function()? movie,
    int? swapsLeft,
    int? secondsLeft,
    int? lastPoints,
    Set<String>? usedMovies,
  }) {
    return CharadesGame(
      players: players ?? this.players,
      settings: settings,
      firstTeam: firstTeam,
      phase: phase ?? this.phase,
      round: round ?? this.round,
      secondTurn: secondTurn ?? this.secondTurn,
      actor: actor ?? this.actor,
      movie: movie == null ? this.movie : movie(),
      swapsLeft: swapsLeft ?? this.swapsLeft,
      secondsLeft: secondsLeft ?? this.secondsLeft,
      lastPoints: lastPoints ?? this.lastPoints,
      usedMovies: usedMovies ?? this.usedMovies,
    );
  }
}
