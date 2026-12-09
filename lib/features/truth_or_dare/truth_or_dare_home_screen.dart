import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';
import '../hub/game_catalog.dart';

/// Truth or Dare's own start screen, opened from its card in the hub.
class TruthOrDareHomeScreen extends StatelessWidget {
  const TruthOrDareHomeScreen({super.key});

  static const tagline =
      'Spin to pick a player, then answer a truth or do a '
      'dare.';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Truth or Dare',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      picture: GameCatalog.pictureFor(AppRoutes.truthOrDare),
      facts: [
        const GameFact(Icons.groups_rounded, '2-12 players'),
        const GameFact(Icons.smartphone_rounded, 'One phone'),
        const GameFact(Icons.sync_rounded, 'Pass it around'),
      ],
      buttons: [
        GameButton(
          label: 'Play',
          icon: Icons.play_arrow_rounded,
          onPressed: () => context.push(AppRoutes.truthOrDareSetup),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.truthOrDareHowToPlay),
    );
  }
}
