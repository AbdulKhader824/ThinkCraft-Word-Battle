import 'player.dart';

/// A Party Room: friends gathered with one code, who play game after game
/// together. The host's phone keeps the room; while a game is played, it
/// runs alongside the room on the same connection.
class PartyRoom {
  PartyRoom({
    required this.code,
    required List<Player> players,
    required this.capacity,
    Set<String> awayIds = const {},
    this.game,
    Map<String, Object?>? settings,
    this.picking = false,
    Set<String> playingIds = const {},
    this.match = 0,
    this.closesAt,
  }) : players = List.unmodifiable(players),
       awayIds = Set.unmodifiable(awayIds),
       playingIds = Set.unmodifiable(playingIds),
       settings = settings == null ? null : Map.unmodifiable(settings);

  final String code;
  final List<Player> players;

  /// How many players the room holds, the host included.
  final int capacity;

  /// Players whose phone lost its connection. They keep their seat and
  /// come back as the same player when their phone reconnects.
  final Set<String> awayIds;

  /// The game the host picked, such as 'pass_the_bomb', or null before
  /// they pick one.
  final String? game;

  /// The picked game's settings, as that game sends them between phones.
  final Map<String, Object?>? settings;

  /// True while the host is choosing a game, so friends know to wait.
  final bool picking;

  /// The players in the game being played, the host included; empty when
  /// nobody is playing.
  final Set<String> playingIds;

  /// How many games have started in this room, so a phone can tell a new
  /// game from the one it already joined.
  final int match;

  /// When an online room closes by itself: the online server keeps a room
  /// for 2 hours at most. Null for nearby rooms, which stay open.
  final DateTime? closesAt;

  bool get isPlaying => playingIds.isNotEmpty;

  /// The smallest room: a host and one friend.
  static const minPlayers = 2;

  Player get host => players.firstWhere((player) => player.isHost);

  Player? playerOrNull(String? id) {
    for (final player in players) {
      if (player.id == id) return player;
    }
    return null;
  }

  int get emptySeats => capacity - players.length;

  bool isAway(String playerId) => awayIds.contains(playerId);

  PartyRoom copyWith({
    List<Player>? players,
    Set<String>? awayIds,
    String? game,
    Map<String, Object?>? settings,
    bool? picking,
    Set<String>? playingIds,
    int? match,
  }) {
    return PartyRoom(
      code: code,
      players: players ?? this.players,
      capacity: capacity,
      awayIds: awayIds ?? this.awayIds,
      game: game ?? this.game,
      settings: settings ?? this.settings,
      picking: picking ?? this.picking,
      playingIds: playingIds ?? this.playingIds,
      match: match ?? this.match,
      closesAt: closesAt,
    );
  }
}
