import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';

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
      note: 'One phone, passed around the group. 2 to 12 players.',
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
