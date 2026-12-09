import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'profile_store.dart';

/// The game's sound effects. Each one is a short WAV file in
/// `assets/sounds/`, made by `tool/generate_sounds.py`.
enum GameSound {
  tap,
  select,
  swipe,
  ready,
  reveal,
  tick,
  lock,
  valid,
  invalid,
  results,
  win,

  /// Pass the Bomb's bomb going off.
  boom;

  /// The path audioplayers expects, which is relative to `assets/`.
  String get asset => 'sounds/$name.wav';
}

/// Plays sound effects. Tests use a fake that records what was played.
abstract interface class SoundPlayer {
  void play(GameSound sound);

  void dispose();
}

/// Plays through audioplayers, with each sound loaded once and kept ready
/// so taps sound instantly.
///
/// Each sound has a small fixed set of players, used in turn so quick
/// repeats can overlap. audioplayers' own AudioPool isn't used: for these
/// quick sounds Android never says a sound has finished, so the pool made
/// a new player for every play and never freed one, and each kept asking
/// for its position on every frame, which slowed the whole app down the
/// longer it was played. Nothing here needs a position, so it's switched
/// off ([quietPlayer]).
class AudioSoundPlayer implements SoundPlayer {
  AudioSoundPlayer() {
    // Play alongside music or other apps, rather than pausing them.
    _context = AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
        .build();
    unawaited(_quietly(() => AudioPlayer.global.setAudioContext(_context)));

    // Load every sound straight away. Loading on first use meant the first
    // play of each sound, such as the first swipe in the hub, was silent.
    for (final sound in GameSound.values) {
      _voices(sound);
    }
  }

  /// Up to this many copies of one sound can overlap, as with fast ticks.
  static const _maxOverlap = 3;

  late final AudioContext _context;
  final _sounds = <GameSound, List<_Voice>>{};
  final _next = <GameSound, int>{};

  List<_Voice> _voices(GameSound sound) {
    return _sounds.putIfAbsent(sound, () {
      // One after another: on Android the players of one sound share its
      // loaded file, and a player set up while the first is still loading
      // copies an empty sound id and never makes a sound.
      final voices = <_Voice>[];
      for (var i = 0; i < _maxOverlap; i++) {
        voices.add(
          _Voice(
            sound,
            _context,
            _quietly,
            after: voices.isEmpty ? null : voices.last.ready,
          ),
        );
      }
      return voices;
    });
  }

  @override
  void play(GameSound sound) {
    final voices = _voices(sound);
    final index = _next[sound] ?? 0;
    _next[sound] = (index + 1) % voices.length;
    voices[index].play();
  }

  /// A sound that fails to play, such as before a web page has been
  /// tapped, must never break the game.
  Future<void> _quietly(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('Sound skipped: $error');
    }
  }

  @override
  void dispose() {
    for (final voices in _sounds.values) {
      for (final voice in voices) {
        voice.dispose();
      }
    }
    _sounds.clear();
  }
}

/// An audioplayers player that never tracks its position. By default every
/// player asks the phone where it is up to on every frame while it plays,
/// which also keeps the app drawing frames non-stop. Nothing here shows a
/// position, so that's switched off.
AudioPlayer quietPlayer({String? playerId}) {
  return AudioPlayer(playerId: playerId)..positionUpdater = null;
}

/// One player of one sound, loaded once and replayed. Its steps run one
/// after another, so a quick replay waits for the last to be set up. It is
/// set up only once [after] is done, and [ready] says when it is.
class _Voice {
  _Voice(
    GameSound sound,
    AudioContext context,
    this._quietly, {
    Future<void>? after,
  }) {
    if (after != null) _queue = after;
    _run(() async {
      await _player.setPlayerMode(PlayerMode.lowLatency);
      await _player.setAudioContext(context);
      await _player.setReleaseMode(ReleaseMode.stop);
      // Waits until the sound has loaded.
      await _player.setSource(AssetSource(sound.asset));
    });
    ready = _queue;
  }

  /// Done once this player's sound has loaded, or failed to.
  late final Future<void> ready;

  final Future<void> Function(Future<void> Function() action) _quietly;
  final _player = quietPlayer();
  Future<void> _queue = Future.value();

  void play() {
    _run(() async {
      // From the start, even if this player is still sounding.
      await _player.stop();
      await _player.resume();
    });
  }

  void dispose() => _run(_player.dispose);

  void _run(Future<void> Function() action) {
    _queue = _queue.then((_) => _quietly(action));
  }
}

final soundPlayerProvider = Provider<SoundPlayer>((ref) {
  final player = AudioSoundPlayer();
  ref.onDispose(player.dispose);
  return player;
});

/// Plays [sound] if the player has sound turned on.
void playSound(WidgetRef ref, GameSound sound) {
  if (ref.read(profileProvider).soundOn) {
    ref.read(soundPlayerProvider).play(sound);
  }
}

/// The same as [playSound], for widgets that only have a [BuildContext].
/// Does nothing outside the app, such as in a widget shown on its own.
void playSoundFrom(BuildContext context, GameSound sound) {
  final ProviderContainer container;
  try {
    container = ProviderScope.containerOf(context, listen: false);
  } on StateError {
    return;
  }
  if (container.read(profileProvider).soundOn) {
    container.read(soundPlayerProvider).play(sound);
  }
}
