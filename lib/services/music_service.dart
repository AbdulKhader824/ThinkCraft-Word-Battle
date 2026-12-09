import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sound_service.dart';

/// The background tunes: one for the menus and one for each game. Each is
/// a looping OGG file in `assets/music/`, made by `tool/generate_music.py`.
enum GameMusic {
  menu('menu'),
  wordBattle('word_battle'),
  guessTheDrawing('guess_the_drawing'),
  theImpostor('the_impostor'),
  mostLikelyTo('most_likely_to'),
  truthOrDare('truth_or_dare'),
  passTheBomb('pass_the_bomb'),
  dumbCharades('dumb_charades');

  const GameMusic(this.file);

  final String file;

  /// The path audioplayers expects, which is relative to `assets/`.
  String get asset => 'music/$file.ogg';
}

/// Plays one tune at a time, on a loop. Tests use a fake that records
/// what would be playing.
abstract interface class MusicPlayer {
  /// Plays [music], or stops when null. The same tune again carries on.
  void play(GameMusic? music);

  /// While the app is in the background.
  void pause();

  void resume();

  void dispose();
}

/// Plays through audioplayers. Requests can arrive faster than the player
/// can act on them, so each one only says what should be playing, and
/// [_apply] catches the player up, one step at a time.
class AudioMusicPlayer implements MusicPlayer {
  AudioMusicPlayer() {
    _run(() async {
      // Alongside the sound effects and other apps, quietly enough that
      // players can still hear each other.
      await _player.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(volume);
    });
  }

  static const volume = 0.35;

  // No position tracking: see quietPlayer.
  final _player = quietPlayer(playerId: 'music');
  Future<void> _queue = Future.value();

  GameMusic? _wanted;
  bool _paused = false;

  GameMusic? _loaded;
  bool _playing = false;

  @override
  void play(GameMusic? music) {
    if (music == _wanted) return;
    _wanted = music;
    _run(_apply);
  }

  @override
  void pause() {
    _paused = true;
    _run(_apply);
  }

  @override
  void resume() {
    _paused = false;
    _run(_apply);
  }

  Future<void> _apply() async {
    final wanted = _paused ? null : _wanted;
    if (wanted == null) {
      if (_playing) {
        await _player.pause();
        _playing = false;
      }
      // Music turned off stays loaded, so turning it on carries on.
      return;
    }
    if (_loaded != wanted) {
      await _player.stop();
      _playing = false;
      await _player.setSource(AssetSource(wanted.asset));
      _loaded = wanted;
    }
    if (!_playing) {
      await _player.resume();
      _playing = true;
    }
  }

  void _run(Future<void> Function() action) {
    _queue = _queue.then((_) async {
      try {
        await action();
      } catch (error) {
        // Music that fails to play must never break the game. Start
        // afresh next time.
        _loaded = null;
        _playing = false;
        debugPrint('Music skipped: $error');
      }
    });
  }

  @override
  void dispose() {
    _run(_player.dispose);
  }
}

final musicPlayerProvider = Provider<MusicPlayer>((ref) {
  final player = AudioMusicPlayer();
  ref.onDispose(player.dispose);
  return player;
});
