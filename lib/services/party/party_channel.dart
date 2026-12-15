import 'dart:async';

import '../nearby/nearby_link.dart';

/// A game played inside a Party Room travels on the room's own connection,
/// as a channel: each game message is wrapped as `{'t': 'g', 'm': ...}`,
/// and `{'t': 'gx'}` hangs the channel up. The games' hosts and clients
/// see an ordinary [NearbyLink] and [NearbyServer], so they don't change,
/// and it works the same nearby and online.
abstract final class ChannelMessage {
  static const data = 'g';
  static const close = 'gx';
}

/// One end of a game's connection, carried by a Party Room [carrier] link.
class ChannelLink implements NearbyLink {
  ChannelLink(this.carrier);

  /// The Party Room connection this channel travels on.
  final NearbyLink carrier;

  // Single-subscription, so messages that arrive before the game listens
  // wait for it rather than being lost.
  final _incoming = StreamController<Map<String, Object?>>();
  final _done = Completer<void>();

  @override
  Stream<Map<String, Object?>> get messages => _incoming.stream;

  @override
  void send(Map<String, Object?> message) {
    if (_done.isCompleted) return;
    carrier.send({'t': ChannelMessage.data, 'm': message});
  }

  @override
  Future<void> get done => _done.future;

  @override
  Future<void> close() async {
    if (_done.isCompleted) return;
    carrier.send({'t': ChannelMessage.close});
    end();
  }

  /// A game message from the other end.
  void deliver(Map<String, Object?> message) {
    if (!_done.isCompleted) _incoming.add(message);
  }

  /// The other end hung up, or the Party Room connection is gone.
  void end() {
    if (_done.isCompleted) return;
    _done.complete();
    unawaited(_incoming.close());
  }
}

/// The host's side of a game played inside a Party Room: each guest's
/// channel arrives as a new link, as if they had connected to the game.
class ChannelServer implements NearbyServer {
  final _links = StreamController<NearbyLink>();
  final _open = <ChannelLink>{};
  bool _closed = false;

  bool get isClosed => _closed;

  @override
  Stream<NearbyLink> get links => _links.stream;

  @override
  int get port => 0;

  /// A guest's phone started talking to the game on [carrier].
  ChannelLink accept(NearbyLink carrier) {
    final link = ChannelLink(carrier);
    if (_closed) {
      link.end();
      return link;
    }
    _open.add(link);
    unawaited(link.done.then((_) => _open.remove(link)));
    _links.add(link);
    return link;
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    for (final link in _open.toList()) {
      await link.close();
    }
    await _links.close();
  }
}
