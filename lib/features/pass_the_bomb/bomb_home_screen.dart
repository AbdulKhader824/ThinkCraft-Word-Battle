import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';

/// Pass the Bomb's own start screen, opened from its card in the hub.
class BombHomeScreen extends StatelessWidget {
  const BombHomeScreen({super.key});

  static const tagline =
      'Solve a quick puzzle to pass the bomb before it pops!';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Pass the Bomb',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      note:
          'Every player uses their own phone, together on the same '
          'Wi-Fi or apart online. 2 to 8 players.',
      buttons: [
        GameButton(
          label: 'Create Room',
          icon: Icons.add_circle_rounded,
          onPressed: () => context.push(AppRoutes.bombCreate),
        ),
        GameButton(
          label: 'Join Room',
          icon: Icons.login_rounded,
          style: GameButtonStyle.sunshine,
          onPressed: () => context.push(AppRoutes.bombJoin),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.bombHowToPlay),
    );
  }
}
