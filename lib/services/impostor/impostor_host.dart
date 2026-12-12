import 'dart:async';

import '../../models/impostor_room.dart';
import '../game_service.dart';
import '../nearby/nearby_link.dart';
import '../nearby/refusal.dart';
import 'impostor_codec.dart';
import 'impostor_engine.dart';
import 'impostor_service.dart';

/// Runs an Impostor room on the host's phone: guests connect through
/// [server], their moves go into [engine], and each guest gets their own
/// view of the room, so the word and the Impostor stay secret.
class ImpostorHost {
  ImpostorHost({required this.engine, required this.server});

  final ImpostorEngine engine;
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
      link.send({'t': ImpostorMessage.closed});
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
        case ImpostorMessage.ready:
          engine.setReady(playerId, message['value'] == true);
        case ImpostorMessage.done:
          engine.clueDone(playerId);
        case ImpostorMessage.vote:
          engine.vote(playerId, message['suspect']! as String);
        case ImpostorMessage.guess:
          engine.guessWord(playerId, message['word']! as String);
        case ImpostorMessage.next:
          engine.nextRound(playerId);
        case ImpostorMessage.leave:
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
    if (message['game'] != ImpostorMessage.game) {
      _refuse(link, 'That room is playing a different game.');
      return;
    }
    if (message['v'] != ImpostorMessage.version) {
      _refuse(
        link,
        Refusal.versionWords(
          hostVersion: ImpostorMessage.version,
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
      if (message['t'] == ImpostorMessage.rejoin) {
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
      link.send({'t': ImpostorMessage.welcome, 'id': playerId});
      _sendRoom(link, playerId);
    } on JoinRefused catch (error) {
      _refuse(link, error.message);
    }
  }

  void _refuse(NearbyLink link, String reason, {String? why}) {
    link.send(
      Refusal.message(
        type: ImpostorMessage.refused,
        hostVersion: ImpostorMessage.version,
        reason: reason,
        why: why,
      ),
    );
    unawaited(link.close());
  }

  void _sendToAll(ImpostorRoom? room) {
    for (final MapEntry(key: link, value: playerId)
        in _guests.entries.toList()) {
      if (room == null) {
        link.send({'t': ImpostorMessage.closed});
        _guests.remove(link);
        unawaited(link.close());
      } else if (!engine.hasPlayer(playerId)) {
        // They didn't press Next Round in time, so they leave the room.
        link.send({'t': ImpostorMessage.removed});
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
    link.send({'t': ImpostorMessage.room, 'room': ImpostorCodec.encode(view)});
  }
}
