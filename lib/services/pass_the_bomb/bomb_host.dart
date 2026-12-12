import 'dart:async';

import '../../models/bomb_room.dart';
import '../game_service.dart';
import '../nearby/nearby_link.dart';
import '../nearby/refusal.dart';
import 'bomb_codec.dart';
import 'bomb_engine.dart';
import 'bomb_service.dart';

/// Runs a Pass the Bomb room on the host's phone: guests connect
/// through [server], their moves go into [engine], and each guest gets
/// their own view of the room, so only the bomb holder gets the puzzle.
class BombHost {
  BombHost({required this.engine, required this.server});

  final BombEngine engine;
  final NearbyServer server;

  /// Each connected guest phone, and which player it is.
  final _guests = <NearbyLink, String>{};
  final _subscriptions = <StreamSubscription<Object?>>[];

  void start() {
    _subscriptions
      ..add(server.links.listen(_accept))
      ..add(engine.roomChanges.listen(_sendToAll));
  }

  Future<void> stop() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    for (final link in _guests.keys.toList()) {
      link.send({'t': BombMessage.closed});
      _guests.remove(link);
      await link.close();
    }
    await server.close();
  }

  void _accept(NearbyLink link) {
    final subscription = link.messages.listen(
      (message) => _handle(link, message),
    );
    unawaited(
      link.done.then((_) {
        subscription.cancel();
        final playerId = _guests.remove(link);
        // The host may only notice an old connection died after the player
        // is already back on a new one. Then they aren't away.
        if (playerId != null && !_guests.containsValue(playerId)) {
          engine.setAway(playerId, away: true);
        }
      }),
    );
  }

  void _handle(NearbyLink link, Map<String, Object?> message) {
    final playerId = _guests[link];
    if (playerId == null) {
      _greet(link, message);
      return;
    }
    try {
      switch (message['t']) {
        case BombMessage.ready:
          engine.setReady(playerId, message['value'] == true);
        case BombMessage.answer:
          engine.answer(
            playerId,
            message['puzzle']! as int,
            message['choice']! as int,
          );
        case BombMessage.leave:
          _guests.remove(link);
          engine.removePlayer(playerId);
          unawaited(link.close());
      }
    } on Object {
      // A message that doesn't make sense changes nothing. The guest gets
      // the room again so their screen catches up.
      _sendRoom(link, playerId);
    }
  }

  /// The first message from a new connection: a new player joining, or a
  /// player coming back after their connection dropped.
  void _greet(NearbyLink link, Map<String, Object?> message) {
    final room = engine.room;
    if (message['game'] != BombMessage.game) {
      _refuse(link, 'That room is playing a different game.');
      return;
    }
    if (message['v'] != BombMessage.version) {
      _refuse(
        link,
        Refusal.versionWords(
          hostVersion: BombMessage.version,
          guestVersion: message['v'],
        ),
        why: Refusal.version,
      );
      return;
    }
    if (room == null) {
      _refuse(link, 'That room has closed.');
      return;
    }
    if (message['code'] != room.code) {
      _refuse(link, 'That room code is not right.');
      return;
    }

    try {
      final String playerId;
      if (message['t'] == BombMessage.rejoin) {
        playerId = message['id']! as String;
        if (!engine.hasPlayer(playerId)) {
          throw const JoinRefused('The game went on without you.');
        }
        final stale = [
          for (final MapEntry(key: old, value: id) in _guests.entries)
            if (id == playerId && old != link) old,
        ];
        for (final old in stale) {
          _guests.remove(old);
          unawaited(old.close());
        }
        engine.setAway(playerId, away: false);
      } else {
        playerId = engine.addPlayer(
          name: message['name']! as String,
          avatarIndex: message['avatar']! as int,
        );
      }
      _guests[link] = playerId;
      link.send({'t': BombMessage.welcome, 'id': playerId});
      _sendRoom(link, playerId);
    } on JoinRefused catch (error) {
      _refuse(link, error.message);
    }
  }

  void _refuse(NearbyLink link, String reason, {String? why}) {
    link.send(
      Refusal.message(
        type: BombMessage.refused,
        hostVersion: BombMessage.version,
        reason: reason,
        why: why,
      ),
    );
    unawaited(link.close());
  }

  void _sendToAll(BombRoom? room) {
    for (final MapEntry(key: link, value: playerId)
        in _guests.entries.toList()) {
      if (room == null) {
        link.send({'t': BombMessage.closed});
        _guests.remove(link);
        unawaited(link.close());
      } else if (!engine.hasPlayer(playerId)) {
        // They are no longer in the room.
        link.send({'t': BombMessage.removed});
        _guests.remove(link);
        unawaited(link.close());
      } else {
        _sendRoom(link, playerId);
      }
    }
  }

  void _sendRoom(NearbyLink link, String playerId) {
    final view = engine.roomFor(playerId);
    if (view == null) return;
    link.send({'t': BombMessage.room, 'room': BombCodec.encode(view)});
  }
}
