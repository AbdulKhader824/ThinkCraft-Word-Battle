import 'dart:async';

import '../../models/party_room.dart';
import '../game_service.dart';
import '../nearby/nearby_link.dart';
import '../nearby/refusal.dart';
import 'party_codec.dart';
import 'party_engine.dart';

/// Runs a Party Room on the host's phone: guests connect through [server]
/// and their moves go into [engine]. Everyone sees the same room.
class PartyHost {
  PartyHost({required this.engine, required this.server});

  final PartyEngine engine;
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
      link.send({'t': PartyMessage.closed});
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
    switch (message['t']) {
      case PartyMessage.ready:
        engine.setReady(playerId, message['value'] == true);
      case PartyMessage.leave:
        _guests.remove(link);
        engine.removePlayer(playerId);
        unawaited(link.close());
    }
  }

  /// The first message from a new connection: a new player joining, or a
  /// player coming back after their connection dropped.
  void _greet(NearbyLink link, Map<String, Object?> message) {
    final room = engine.room;
    if (message['game'] != PartyMessage.game) {
      // Older apps only know single-game rooms, and show these words.
      _refuse(
        link,
        'That code is for a Party Room. Update PlayPals, then join it from '
        'the Party Room tab.',
      );
      return;
    }
    if (message['v'] != PartyMessage.version) {
      _refuse(
        link,
        Refusal.versionWords(
          hostVersion: PartyMessage.version,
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
      if (message['t'] == PartyMessage.rejoin) {
        playerId = message['id']! as String;
        if (!engine.hasPlayer(playerId)) {
          throw const JoinRefused('You are no longer in that room.');
        }
        final stale = [
          for (final MapEntry(key: old, value: id) in _guests.entries)
            if (id == playerId && old != link) old,
        ];
        for (final old in stale) {
          _guests.remove(old);
          unawaited(old.close());
        }
        _guests[link] = playerId;
        engine.setAway(playerId, away: false);
      } else {
        playerId = engine.addPlayer(
          name: message['name']! as String,
          avatarIndex: message['avatar']! as int,
        );
        _guests[link] = playerId;
      }
      link.send({'t': PartyMessage.welcome, 'id': playerId});
      _sendRoom(link, engine.room);
    } on JoinRefused catch (error) {
      _refuse(link, error.message);
    }
  }

  void _refuse(NearbyLink link, String reason, {String? why}) {
    link.send(
      Refusal.message(
        type: PartyMessage.refused,
        hostVersion: PartyMessage.version,
        reason: reason,
        why: why,
      ),
    );
    unawaited(link.close());
  }

  void _sendToAll(PartyRoom? room) {
    for (final MapEntry(key: link, value: playerId)
        in _guests.entries.toList()) {
      if (room == null) {
        link.send({'t': PartyMessage.closed});
        _guests.remove(link);
        unawaited(link.close());
      } else if (!engine.hasPlayer(playerId)) {
        link.send({'t': PartyMessage.removed});
        _guests.remove(link);
        unawaited(link.close());
      } else {
        _sendRoom(link, room);
      }
    }
  }

  void _sendRoom(NearbyLink link, PartyRoom? room) {
    if (room == null) return;
    link.send({'t': PartyMessage.room, 'room': PartyCodec.encode(room)});
  }
}
