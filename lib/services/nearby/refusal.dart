/// How a host turns a phone away, shared by every game's host and client.
///
/// A refusal carries the host's protocol version (`v`) and, for a version
/// mismatch, `why: 'version'`, beside the words to show (`reason`). Older
/// app versions only read `reason`, so they keep working; newer ones use
/// `why` and `v` to tell the right person to update: the guest, or the
/// host.
abstract final class Refusal {
  /// `why` for a refusal because the two phones' versions differ.
  static const version = 'version';

  /// What hosts said about versions before refusals carried `why` and `v`.
  /// Those hosts are all on protocol version 1.
  static const oldVersionWords = 'Update the app so you can join this room.';

  /// Shown when the host's app is the older one.
  static const hostOlder =
      "The host's app is older than yours. Ask them to update PlayPals, "
      'then try again.';

  /// Shown when this phone's app is the older one.
  static const guestOlder =
      "Your app is older than the host's. Update PlayPals, then try again.";

  /// The host's refusal, sent with message type [type] ('refused' in every
  /// game) and the host's protocol [hostVersion].
  static Map<String, Object?> message({
    required String type,
    required int hostVersion,
    required String reason,
    String? why,
  }) => {'t': type, 'reason': reason, 'v': hostVersion, 'why': ?why};

  /// The words a host sends when a guest's [guestVersion] isn't its own.
  /// Older guests show these as they are, so they must be right for them.
  static String versionWords({
    required int hostVersion,
    required Object? guestVersion,
  }) {
    if (guestVersion is int && guestVersion > hostVersion) return hostOlder;
    return guestOlder;
  }

  /// The words to show for a host's refusal [message], on a phone whose
  /// protocol version is [myVersion].
  static String words(Map<String, Object?> message, {required int myVersion}) {
    final reason = message['reason'] as String? ?? "Couldn't join.";
    final hostVersion = message['v'];
    if (message['why'] == version && hostVersion is int) {
      if (hostVersion < myVersion) return hostOlder;
      if (hostVersion > myVersion) return guestOlder;
      return reason;
    }
    // A host from before refusals carried `why` and `v` is on version 1,
    // and only refuses a version it doesn't share, so this phone is newer.
    if (message['why'] == null &&
        hostVersion == null &&
        reason == oldVersionWords) {
      return hostOlder;
    }
    return reason;
  }
}
