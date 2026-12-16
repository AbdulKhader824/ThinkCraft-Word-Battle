import 'dart:async';

import '../../models/party_room.dart';
import '../game_service.dart';
import '../nearby/nearby_link.dart';
import '../nearby/refusal.dart';
import 'party_channel.dart';
import 'party_codec.dart';

/// Why a friend's Party Room ended without this phone leaving it.
enum PartyEnd {
  /// The host closed it (or left).
  closed,

  /// The connection dropped and couldn't get back.
  lost,
}

/// Sits in a friend's Party Room from a guest's phone. The host's phone
/// keeps the room; this shows the room the host sends, and reconnects by
/// itself if the connection drops for a moment.
class PartyClient {
  PartyClient({
    required this.connect,
    this.reconnectTries = 5,
    this.reconnectGap = const Duration(seconds: 2),
  });

  final NearbyConnector connect;
  final int reconnectTries;
  final Duration reconnectGap;

  final _changes = StreamController<PartyRoom?>.broadcast();

  NearbyLink? _link;
  StreamSubscription<Map<String, Object?>>? _subscription;
  PartyRoom? _room;
  String? _playerId;
  String? _address;
  int? _port;
  bool _ended = false;
  PartyEnd? _endedBy;
  Completer<void>? _greeting;

  /// Why the room ended, if it ended without this phone leaving it.
  PartyEnd? get endedBy => _endedBy;

  /// The open channel to the game the room is playing, if any.
  ChannelLink? _channel;

  PartyRoom? get room => _room;

  Stream<PartyRoom?> get roomChanges => _changes.stream;

  String? get localPlayerId => _room == null ? null : _playerId;

  Future<void> join({
    required String address,
    required int port,
    required String roomCode,
    required String playerName,
    required int avatarIndex,
  }) async {
    _ended = false;
    _endedBy = null;
    _address = address;
    _port = port;
    await _open({
      't': PartyMessage.join,
      'game': PartyMessage.game,
      'v': PartyMessage.version,
      'code': roomCode,
      'name': playerName,
      'avatar': avatarIndex,
    });
  }

  Future<void> _open(Map<String, Object?> hello) async {
    final NearbyLink link;
    try {
      link = await connect(_address!, _port!);
    } on JoinRefused {
      // An online room's relay says why, in words for the player.
      rethrow;
    } on Object {
      throw const JoinRefused(
        "Couldn't reach that room. Check you're on the same Wi-Fi.",
      );
    }
    _link = link;
    _greeting = Completer<void>();
    await _subscription?.cancel();
    _subscription = link.messages.listen(_handle);
    unawaited(link.done.then((_) => _onDropped(link)));

    link.send(hello);
    try {
      await _greeting!.future.timeout(const Duration(seconds: 6));
    } on TimeoutException {
      await link.close();
      throw const JoinRefused("That room didn't answer. Try again.");
    }
  }

  void _handle(Map<String, Object?> message) {
    switch (message['t']) {
      case ChannelMessage.data:
        _channel?.deliver(message['m']! as Map<String, Object?>);
      case ChannelMessage.close:
        _channel?.end();
        _channel = null;
      case PartyMessage.welcome:
        _playerId = message['id']! as String;
        final greeting = _greeting;
        if (greeting != null && !greeting.isCompleted) greeting.complete();
      case PartyMessage.refused:
        _ended = true;
        final reason = Refusal.words(message, myVersion: PartyMessage.version);
        final greeting = _greeting;
        if (greeting != null && !greeting.isCompleted) {
          greeting.completeError(JoinRefused(reason));
        }
      case PartyMessage.room:
        _publish(PartyCodec.decode(message['room']! as Map<String, Object?>));
      case PartyMessage.closed:
        _endedBy = PartyEnd.closed;
        _end();
      case PartyMessage.removed:
        _end();
    }
  }

  Future<void> _onDropped(NearbyLink link) async {
    if (identical(_channel?.carrier, link)) {
      _channel?.end();
      _channel = null;
    }
    if (_ended || link != _link || _room == null) return;
    // Let go of the dead connection, so a game can't open a channel on it
    // while the room reconnects.
    _link = null;
    for (var attempt = 0; attempt < reconnectTries; attempt++) {
      await Future<void>.delayed(reconnectGap);
      if (_ended) return;
      try {
        await _open({
          't': PartyMessage.rejoin,
          'game': PartyMessage.game,
          'v': PartyMessage.version,
          'code': _room?.code,
          'id': _playerId,
        });
        return;
      } on JoinRefused {
        if (_ended) break;
      }
    }
    if (_ended) return;
    _endedBy = PartyEnd.lost;
    _end();
  }

  void _publish(PartyRoom? room) {
    _room = room;
    if (!_changes.isClosed) _changes.add(room);
  }

  void _end() {
    _ended = true;
    _channel?.end();
    _channel = null;
    final link = _link;
    _link = null;
    unawaited(_subscription?.cancel());
    if (link != null) unawaited(link.close());
    if (_room != null) _publish(null);
  }

  /// Opens a channel to the game the room is playing, for that game's
  /// client to use as its connection. Throws while the room's own
  /// connection is down, so the game's client tries again later.
  Future<NearbyLink> openChannel() async {
    final link = _link;
    if (link == null || _ended) throw StateError('Not connected.');
    final old = _channel;
    if (old != null) await old.close();
    return _channel = ChannelLink(link);
  }

  Future<void> setReady(bool ready) async {
    _link?.send({'t': PartyMessage.ready, 'value': ready});
  }

  Future<void> leaveRoom() async {
    final link = _link;
    _ended = true;
    link?.send({'t': PartyMessage.leave});
    // Lets the goodbye go before hanging up, so the host hears a player
    // leaving rather than a dropped connection, which would keep their
    // seat.
    if (link != null) await Future<void>.delayed(Duration.zero);
    _end();
  }

  void dispose() {
    _ended = true;
    unawaited(_subscription?.cancel());
    unawaited(_link?.close());
    _changes.close();
  }
}
