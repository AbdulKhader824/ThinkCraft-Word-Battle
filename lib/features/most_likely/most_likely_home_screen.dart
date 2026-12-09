import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';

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
      note:
          'Every player uses their own phone, together on the same '
          'Wi-Fi or apart online. 3 to 8 players.',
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
