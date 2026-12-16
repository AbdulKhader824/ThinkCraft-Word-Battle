import 'package:clock/clock.dart';

import '../../models/party_room.dart';
import '../../models/player.dart';

/// The messages a Party Room's phones send each other. Each carries
/// `'game': 'party'` on joining, so a phone that came for one game, or an
/// older app, is turned away with words it can show.
abstract final class PartyMessage {
  static const game = 'party';

  /// Raised whenever the messages change in a way older phones can't read.
  static const version = 1;

  static const join = 'join';
  static const rejoin = 'rejoin';
  static const welcome = 'welcome';
  static const refused = 'refused';
  static const room = 'room';
  static const leave = 'leave';
  static const ready = 'ready';
  static const closed = 'closed';
  static const removed = 'removed';
}

/// Turns a [PartyRoom] into JSON to send between phones, and back.
abstract final class PartyCodec {
  static Map<String, Object?> encode(PartyRoom room) => {
    'code': room.code,
    'capacity': room.capacity,
    'players': [
      for (final player in room.players)
        {
          'id': player.id,
          'name': player.name,
          'avatar': player.avatarIndex,
          'host': player.isHost,
          'ready': player.isReady,
        },
    ],
    'away': room.awayIds.toList(),
    'game': room.game,
    'settings': room.settings,
    'picking': room.picking,
    'playing': room.playingIds.toList(),
    'match': room.match,
    // As time left, because phone clocks differ.
    'closesIn': room.closesAt?.difference(clock.now()).inMilliseconds,
  };

  static PartyRoom decode(Map<String, Object?> json) {
    return PartyRoom(
      code: json['code']! as String,
      capacity: json['capacity']! as int,
      players: [
        for (final player in json['players']! as List<Object?>)
          _player(player! as Map<String, Object?>),
      ],
      awayIds: {for (final id in json['away']! as List<Object?>) id! as String},
      game: json['game'] as String?,
      settings: json['settings'] as Map<String, Object?>?,
      picking: json['picking'] as bool? ?? false,
      playingIds: {
        for (final id in json['playing'] as List<Object?>? ?? const [])
          id! as String,
      },
      match: json['match'] as int? ?? 0,
      closesAt: switch (json['closesIn']) {
        final int ms => clock.now().add(Duration(milliseconds: ms)),
        _ => null,
      },
    );
  }

  static Player _player(Map<String, Object?> json) {
    return Player(
      id: json['id']! as String,
      name: json['name']! as String,
      avatarIndex: json['avatar']! as int,
      isHost: json['host']! as bool,
      isReady: json['ready']! as bool,
    );
  }
}
