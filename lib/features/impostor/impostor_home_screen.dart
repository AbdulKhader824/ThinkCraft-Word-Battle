import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';

/// The Impostor's own start screen, opened from its card in the hub.
class ImpostorHomeScreen extends StatelessWidget {
  const ImpostorHomeScreen({super.key});

  static const tagline = 'One of you doesn\'t know the word. Find them!';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'The Impostor',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      note:
          'Every player uses their own phone, on the same Wi-Fi or '
          'hotspot. Clues are said out loud, so sit together. '
          '3 to 8 players.',
      buttons: [
        GameButton(
          label: 'Create Room',
          icon: Icons.add_circle_rounded,
          onPressed: () => context.push(AppRoutes.impostorCreate),
        ),
        GameButton(
          label: 'Join Room',
          icon: Icons.login_rounded,
          style: GameButtonStyle.sunshine,
          onPressed: () => context.push(AppRoutes.impostorJoin),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.impostorHowToPlay),
    );
  }
}
