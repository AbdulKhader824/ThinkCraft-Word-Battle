import 'dart:math';

import '../../models/bomb_room.dart';

/// Pass the Bomb's rules that don't need a clock: who gets the bomb next,
/// and the final places.
abstract final class BombRules {
  /// Who [from] passes the bomb to: a random player still in, never
  /// themselves, and not straight back to whoever passed it to them unless
  /// there's nobody else. Players who are away are only picked if nobody
  /// else is left. Null if there's nobody at all.
  static String? nextHolder(BombRoom room, String? from, Random random) {
    final others = [
      for (final player in room.stillIn)
        if (player.id != from) player.id,
    ];
    final here = others.where((id) => !room.awayIds.contains(id)).toList();
    var pool = here.isEmpty ? others : here;
    final passer = room.passerId;
    if (pool.length > 1 && pool.contains(passer)) {
      pool = [...pool]..remove(passer);
    }
    if (pool.isEmpty) return null;
    return pool[random.nextInt(pool.length)];
  }

  /// Who holds a new bomb first: anyone still in who is here.
  static String? firstHolder(BombRoom room, Random random) {
    final stillIn = [for (final player in room.stillIn) player.id];
    final here = stillIn.where((id) => !room.awayIds.contains(id)).toList();
    final pool = here.isEmpty ? stillIn : here;
    if (pool.isEmpty) return null;
    return pool[random.nextInt(pool.length)];
  }

  /// Final places. Everyone still in shares 1st; then the players who went
  /// out, the last out placed highest.
  static List<({String playerId, int place})> places(BombRoom room) {
    final out = [
      for (final id in room.outIds.reversed)
        if (room.playerOrNull(id) != null) id,
    ];
    final stillIn = [
      for (final player in room.players)
        if (!out.contains(player.id)) player.id,
    ];
    return [
      for (final id in stillIn) (playerId: id, place: 1),
      for (final (index, id) in out.indexed)
        (playerId: id, place: stillIn.length + index + 1),
    ];
  }

  /// The players who solved the most puzzles. Empty if nobody solved one.
  static List<String> quickest(BombRoom room) {
    final most = room.passes.values.fold(0, max);
    if (most == 0) return const [];
    return [
      for (final player in room.players)
        if (room.passesOf(player.id) == most) player.id,
    ];
  }
}
