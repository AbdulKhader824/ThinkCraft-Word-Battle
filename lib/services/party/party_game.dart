import '../nearby/nearby_link.dart';

/// A game a Party Room can play inside itself. Each game's App service
/// implements it alongside its own service, so its screens work unchanged.
abstract interface class PartyGame {
  /// The game's room on this phone, or null when not in one.
  Object? get room;

  Stream<Object?> get roomChanges;

  /// Hosts the game on [server], the Party Room's channels, with the
  /// room's [code]. Once [expected] players (the host included) have
  /// joined, or after [startWithin], the game starts by itself: everyone
  /// already agreed to play in the Party Room, so there is no game lobby.
  /// With too few players by then, the game closes.
  Future<void> hostInParty({
    required NearbyServer server,
    required String code,
    required String hostName,
    required int avatarIndex,
    required int capacity,
    required Map<String, Object?> settings,
    required int expected,
    required bool online,
    Duration startWithin,
  });

  /// Joins the game the Party Room's host started, through [connect],
  /// which opens a channel on the Party Room's connection.
  Future<void> joinInParty({
    required NearbyConnector connect,
    required String code,
    required String playerName,
    required int avatarIndex,
    required bool online,
  });

  /// Leaves the game. The host leaving ends it for everyone.
  Future<void> leaveRoom();
}

/// How long a game started from a Party Room waits for everyone's phone
/// to join it before starting with those who have.
const partyStartWithin = Duration(seconds: 15);
