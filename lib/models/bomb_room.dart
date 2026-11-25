import 'player.dart';

/// The stages of Pass the Bomb.
enum BombPhase {
  /// Waiting for friends to join and get ready.
  lobby,

  /// The bomb is lit. Whoever holds it solves puzzles to pass it on.
  fuse,

  /// It went off: who it caught, and the lives they have left.
  boom,

  /// One player is left standing: the winner, and everyone's places.
  results,
}

/// How hard the puzzles are.
enum PuzzleLevel {
  easy('Easy', 'Counting, adding and small numbers'),
  medium('Medium', 'Bigger sums, times tables and patterns'),
  hard('Hard', 'Big sums, dividing and tricky patterns');

  const PuzzleLevel(this.label, this.detail);

  final String label;
  final String detail;
}

/// A quick puzzle with four answers to tap, one of them right.
class BombPuzzle {
  BombPuzzle({
    required this.prompt,
    required List<String> options,
    required this.answer,
  }) : options = List.unmodifiable(options) {
    if (options.length != 4 || options.toSet().length != 4) {
      throw ArgumentError.value(options, 'options', 'Need 4 different.');
    }
    if (answer < 0 || answer >= 4) {
      throw ArgumentError.value(answer, 'answer', 'Not one of the options.');
    }
  }

  /// Such as "7 + 5 = ?" or "Which is the odd one out?".
  final String prompt;
  final List<String> options;

  /// Which option is right, from 0.
  final int answer;
}

/// The host's choices for a Pass the Bomb room.
class BombSettings {
  BombSettings({this.lives = defaultLives, this.level = PuzzleLevel.easy}) {
    if (!livesOptions.contains(lives)) {
      throw ArgumentError.value(lives, 'lives', 'Not an option.');
    }
  }

  static const livesOptions = [1, 2, 3];
  static const defaultLives = 2;

  /// How many times the bomb can catch a player before they're out.
  final int lives;
  final PuzzleLevel level;
}

/// A Pass the Bomb room, as one player may see it.
///
/// The host's phone keeps the whole room, including when the bomb goes
/// off. Nobody else ever learns that: they only hear [hurry] near the end.
/// Only the player holding the bomb gets the [puzzle].
class BombRoom {
  BombRoom({
    required this.code,
    required List<Player> players,
    required this.settings,
    this.capacity = 8,
    this.phase = BombPhase.lobby,
    this.bombNumber = 0,
    this.holderId,
    this.passerId,
    this.puzzle,
    this.puzzleNumber = 0,
    this.lockedUntil,
    this.deadline,
    this.hurry = false,
    this.poppedId,
    Map<String, int> livesLost = const {},
    List<String> outIds = const [],
    Map<String, int> passes = const {},
    Set<String> awayIds = const {},
  }) : players = List.unmodifiable(players),
       livesLost = Map.unmodifiable(livesLost),
       outIds = List.unmodifiable(outIds),
       passes = Map.unmodifiable(passes),
       awayIds = Set.unmodifiable(awayIds);

  final String code;
  final List<Player> players;
  final BombSettings settings;

  /// The most players the room holds.
  final int capacity;
  final BombPhase phase;

  /// Which bomb this is, from 1. Zero in the lobby.
  final int bombNumber;

  /// Who is holding the bomb.
  final String? holderId;

  /// Who passed it to them. Null for the first holder of a bomb.
  final String? passerId;

  /// The holder's puzzle. Only the holder's phone gets it.
  final BombPuzzle? puzzle;

  /// Counts every puzzle, so an answer to an old one is ignored.
  final int puzzleNumber;

  /// After a wrong answer, the holder can't answer again until then.
  final DateTime? lockedUntil;

  /// When the boom stage ends. The fuse's end is only on the host's phone.
  final DateTime? deadline;

  /// The fuse is nearly gone, so the ticking speeds up.
  final bool hurry;

  /// Who the last bomb caught.
  final String? poppedId;

  /// How many times the bomb has caught each player.
  final Map<String, int> livesLost;

  /// Players with no lives left, first out first.
  final List<String> outIds;

  /// Puzzles each player solved, passing the bomb on.
  final Map<String, int> passes;

  /// Players whose phones lost their connection.
  final Set<String> awayIds;

  static const minPlayers = 2;

  /// The fuse burns for a random time in this range, so nobody knows.
  static const fuseShortest = Duration(seconds: 20);
  static const fuseLongest = Duration(seconds: 40);

  /// The ticking speeds up for this last part of the fuse.
  static const hurryTime = Duration(seconds: 5);
  static const boomTime = Duration(seconds: 5);

  /// A wrong answer locks the holder out for this long.
  static const wrongLock = Duration(seconds: 2);

  Player get host => players.firstWhere((player) => player.isHost);

  Player? playerOrNull(String? id) {
    for (final player in players) {
      if (player.id == id) return player;
    }
    return null;
  }

  int livesLeft(String playerId) {
    final left = settings.lives - (livesLost[playerId] ?? 0);
    return left < 0 ? 0 : left;
  }

  bool isOut(String playerId) => livesLeft(playerId) == 0;

  /// Players with lives left, in joining order.
  List<Player> get stillIn => [
    for (final player in players)
      if (!isOut(player.id)) player,
  ];

  int passesOf(String playerId) => passes[playerId] ?? 0;

  int get emptySeats =>
      capacity > players.length ? capacity - players.length : 0;

  /// True when the host can start: at least 2 players, all ready.
  bool get canStart =>
      players.length >= minPlayers && players.every((player) => player.isReady);

  BombRoom copyWith({
    List<Player>? players,
    BombPhase? phase,
    int? bombNumber,
    String? Function()? holderId,
    String? Function()? passerId,
    BombPuzzle? Function()? puzzle,
    int? puzzleNumber,
    DateTime? Function()? lockedUntil,
    DateTime? Function()? deadline,
    bool? hurry,
    String? Function()? poppedId,
    Map<String, int>? livesLost,
    List<String>? outIds,
    Map<String, int>? passes,
    Set<String>? awayIds,
  }) {
    return BombRoom(
      code: code,
      players: players ?? this.players,
      settings: settings,
      capacity: capacity,
      phase: phase ?? this.phase,
      bombNumber: bombNumber ?? this.bombNumber,
      holderId: holderId == null ? this.holderId : holderId(),
      passerId: passerId == null ? this.passerId : passerId(),
      puzzle: puzzle == null ? this.puzzle : puzzle(),
      puzzleNumber: puzzleNumber ?? this.puzzleNumber,
      lockedUntil: lockedUntil == null ? this.lockedUntil : lockedUntil(),
      deadline: deadline == null ? this.deadline : deadline(),
      hurry: hurry ?? this.hurry,
      poppedId: poppedId == null ? this.poppedId : poppedId(),
      livesLost: livesLost ?? this.livesLost,
      outIds: outIds ?? this.outIds,
      passes: passes ?? this.passes,
      awayIds: awayIds ?? this.awayIds,
    );
  }
}
