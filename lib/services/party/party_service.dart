import '../../models/party_room.dart';
import '../rules/party_games.dart';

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

  /// The host is choosing a game, or stopped: friends see who is choosing.
  Future<void> setPicking(bool picking);

  /// The host picks [game] with its [settings] (as [PartyGames] encodes
  /// them). Only the host can.
  Future<void> pickGame(String game, Map<String, Object?> settings);

  /// A guest is ready to play the picked game, or not any more.
  Future<void> setReady(bool ready);

  /// Whether this phone is in the game being played (or joining it).
  bool get inGame;

  /// The host starts the picked game: every phone here moves into it.
  Future<void> startGame();

  /// Leaves the game being played, back to the room. The host doing this
  /// ends the game for everyone.
  Future<void> backToRoom();

  /// Leaves the room. The host leaving closes it for everyone.
  Future<void> leaveRoom();

  void dispose();
}

/// What a friend is told when the host closes the Party Room.
String partyClosedBy(String hostName) => '$hostName closed the room.';

/// What a friend is told when their connection to the room is lost.
const partyConnectionLost =
    'Lost the connection to the room. Check your internet or Wi-Fi, then '
    'join again with the code.';
