import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';
import '../hub/game_catalog.dart';

/// Guess the Drawing's own start screen, opened from its card in the hub.
class DrawingHomeScreen extends StatelessWidget {
  const DrawingHomeScreen({super.key});

  static const tagline = 'Draw it. Guess it. Fastest wins!';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Guess the Drawing',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      picture: GameCatalog.pictureFor(AppRoutes.drawing),
      facts: [
        const GameFact(Icons.groups_rounded, '2-8 players'),
        const GameFact(Icons.phone_android_rounded, 'Own phones'),
        const GameFact(Icons.wifi_rounded, 'Online or Wi-Fi'),
      ],
      buttons: [
        GameButton(
          label: 'Create Room',
          icon: Icons.add_circle_rounded,
          onPressed: () => context.push(AppRoutes.drawingCreate),
        ),
        GameButton(
          label: 'Join Room',
          icon: Icons.login_rounded,
          style: GameButtonStyle.sunshine,
          onPressed: () => context.push(AppRoutes.drawingJoin),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.drawingHowToPlay),
    );
  }
}
