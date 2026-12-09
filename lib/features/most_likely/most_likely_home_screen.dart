import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';
import '../hub/game_catalog.dart';

/// Most Likely To...'s own start screen, opened from its card in the hub.
class MostLikelyHomeScreen extends StatelessWidget {
  const MostLikelyHomeScreen({super.key});

  static const tagline = 'Vote for who fits each funny question best.';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Most Likely To...',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      picture: GameCatalog.pictureFor(AppRoutes.mostLikely),
      facts: [
        const GameFact(Icons.groups_rounded, '3-8 players'),
        const GameFact(Icons.phone_android_rounded, 'Own phones'),
        const GameFact(Icons.wifi_rounded, 'Online or Wi-Fi'),
      ],
      buttons: [
        GameButton(
          label: 'Create Room',
          icon: Icons.add_circle_rounded,
          onPressed: () => context.push(AppRoutes.mostLikelyCreate),
        ),
        GameButton(
          label: 'Join Room',
          icon: Icons.login_rounded,
          style: GameButtonStyle.sunshine,
          onPressed: () => context.push(AppRoutes.mostLikelyJoin),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.mostLikelyHowToPlay),
    );
  }
}
