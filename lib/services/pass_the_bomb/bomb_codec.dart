import 'package:clock/clock.dart';

import '../../models/bomb_room.dart';
import '../../models/player.dart';

/// Turns a [BombRoom] into JSON to send between phones, and back.
///
/// Timers travel as time left rather than a clock time, because phone
/// clocks differ; each phone turns the time left back into a deadline on
/// its own clock.
abstract final class BombCodec {
  static Map<String, Object?> encode(BombRoom room) {
    int? msLeft(DateTime? time) => time?.difference(clock.now()).inMilliseconds;
    final puzzle = room.puzzle;
    return {
      'code': room.code,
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
      'settings': {
        'lives': room.settings.lives,
        'level': room.settings.level.name,
      },
      'capacity': room.capacity,
      'phase': room.phase.name,
      'bomb': room.bombNumber,
      'holder': room.holderId,
      'passer': room.passerId,
      'puzzle': puzzle == null
          ? null
          : {
              'prompt': puzzle.prompt,
              'options': puzzle.options,
              'answer': puzzle.answer,
            },
      'puzzleNumber': room.puzzleNumber,
      'lockMs': msLeft(room.lockedUntil),
      'msLeft': msLeft(room.deadline),
      'hurry': room.hurry,
      'popped': room.poppedId,
      'lost': room.livesLost,
      'out': room.outIds,
      'passes': room.passes,
      'away': room.awayIds.toList(),
    };
  }

  static BombRoom decode(Map<String, Object?> json) {
    final settings = json['settings']! as Map<String, Object?>;
    DateTime? later(Object? ms) =>
        ms == null ? null : clock.now().add(Duration(milliseconds: ms as int));
    List<String> strings(Object? list) => [
      for (final value in list! as List<Object?>) value! as String,
    ];
    Map<String, int> counts(Object? map) => {
      for (final MapEntry(:key, :value)
          in (map! as Map<String, Object?>).entries)
        key: value! as int,
    };
    final puzzle = json['puzzle'] as Map<String, Object?>?;

    return BombRoom(
      code: json['code']! as String,
      players: [
        for (final player in json['players']! as List<Object?>)
          _player(player! as Map<String, Object?>),
      ],
      settings: BombSettings(
        lives: settings['lives']! as int,
        level: PuzzleLevel.values.byName(settings['level']! as String),
      ),
      capacity: json['capacity']! as int,
      phase: BombPhase.values.byName(json['phase']! as String),
      bombNumber: json['bomb']! as int,
      holderId: json['holder'] as String?,
      passerId: json['passer'] as String?,
      puzzle: puzzle == null
          ? null
          : BombPuzzle(
              prompt: puzzle['prompt']! as String,
              options: strings(puzzle['options']),
              answer: puzzle['answer']! as int,
            ),
      puzzleNumber: json['puzzleNumber']! as int,
      lockedUntil: later(json['lockMs']),
      deadline: later(json['msLeft']),
      hurry: json['hurry']! as bool,
      poppedId: json['popped'] as String?,
      livesLost: counts(json['lost']),
      outIds: strings(json['out']),
      passes: counts(json['passes']),
      awayIds: strings(json['away']).toSet(),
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
