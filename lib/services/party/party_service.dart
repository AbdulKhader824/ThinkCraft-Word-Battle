import '../../models/party_room.dart';

/// Everything the Party Room's screens can ask of it.
///
/// Screens only use this interface, so they don't know whether this phone
/// is the host or a guest, and tests can use a fake.
abstract interface class PartyService {
  /// The room as this player sees it, or null when not in one.
  PartyRoom? get room;

  Stream<PartyRoom?> get roomChanges;

  String? get localPlayerId;

  /// Where friends nearby can reach a room this phone hosts, for typing in
  /// if it doesn't show up by itself. Null when not hosting nearby.
  String? get hostAddress;

  /// True in an online room, played through the internet.
  bool get isOnline;

  /// Opens a room on this phone, for friends nearby or, with [online],
  /// anywhere. Throws [JoinRefused] (from game_service.dart) if the
  /// network can't be used.
  Future<void> createRoom({
    required String playerName,
    required int avatarIndex,
    required int capacity,
    bool online = false,
  });

  /// Joins a friend's room with only its code: a room announced nearby if
  /// there is one, otherwise the online room with that code. Throws
  /// [JoinRefused] when it can't.
  Future<void> joinRoom({
    required String playerName,
    required int avatarIndex,
    required String roomCode,
  });

  /// Leaves the room. The host leaving closes it for everyone.
  Future<void> leaveRoom();

  void dispose();
}
