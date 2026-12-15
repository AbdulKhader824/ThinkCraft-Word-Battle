import 'player.dart';

/// A Party Room: friends gathered with one code, who play game after game
/// together. The host's phone keeps the room; the games themselves arrive
/// in later phases (see docs/party-room-plan.md).
class PartyRoom {
  PartyRoom({
    required this.code,
    required List<Player> players,
    required this.capacity,
    Set<String> awayIds = const {},
  }) : players = List.unmodifiable(players),
       awayIds = Set.unmodifiable(awayIds);

  final String code;
  final List<Player> players;

  /// How many players the room holds, the host included.
  final int capacity;

  /// Players whose phone lost its connection. They keep their seat and
  /// come back as the same player when their phone reconnects.
  final Set<String> awayIds;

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

  PartyRoom copyWith({List<Player>? players, Set<String>? awayIds}) {
    return PartyRoom(
      code: code,
      players: players ?? this.players,
      capacity: capacity,
      awayIds: awayIds ?? this.awayIds,
    );
  }
}
