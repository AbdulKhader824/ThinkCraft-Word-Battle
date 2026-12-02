import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/charades_game.dart';
import 'charades_movies.dart';
import 'rules/charades_rules.dart';

/// The randomness Dumb Charades uses. Tests replace it with a seeded one.
final charadesRandomProvider = Provider<Random>((ref) => Random());

/// The Dumb Charades game on this phone, or null when none is being
/// played. One phone, passed around, so it all lives here.
class CharadesNotifier extends Notifier<CharadesGame?> {
  @override
  CharadesGame? build() => null;

  Random get _random => ref.read(charadesRandomProvider);

  String _pick(MovieEra era, Set<String> used) =>
      CharadesMovies.pick(era, used, _random);

  void start(
    List<String> names,
    List<CharadesTeam> teams,
    CharadesSettings settings,
  ) {
    state = CharadesRules.start(names, teams, settings, _random);
  }

  /// The same players, teams and settings, from the start.
  void playAgain() {
    final game = state;
    if (game == null) return;
    start(
      [for (final player in game.players) player.name],
      [for (final player in game.players) player.team],
      game.settings,
    );
  }

  void reveal() => _update((game) => CharadesRules.reveal(game, _pick));

  void swap() => _update((game) => CharadesRules.swap(game, _pick));

  void startActing() => _update(CharadesRules.startActing);

  void tick() => _update(CharadesRules.tick);

  void gotIt() => _update(CharadesRules.gotIt);

  void giveUp() => _update(CharadesRules.giveUp);

  void next() => _update(CharadesRules.next);

  void finish() => _update(CharadesRules.finish);

  void clear() => state = null;

  void _update(CharadesGame Function(CharadesGame game) move) {
    final game = state;
    if (game != null) state = move(game);
  }
}

final charadesProvider = NotifierProvider<CharadesNotifier, CharadesGame?>(
  CharadesNotifier.new,
);
