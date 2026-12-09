import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';
import '../hub/game_catalog.dart';

/// Word Battle's own start screen, opened from its card in the hub. Each
/// room plays one game, so Create and Join live here.
class WordBattleScreen extends StatelessWidget {
  const WordBattleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Word Battle',
      onBack: () => goBackOrHome(context),
      tagline: AppStrings.wordBattleTagline,
      picture: GameCatalog.pictureFor(AppRoutes.wordBattle),
      facts: [
        const GameFact(Icons.groups_rounded, '2-8 players'),
        const GameFact(Icons.phone_android_rounded, 'Own phones'),
        const GameFact(Icons.wifi_rounded, 'Online or Wi-Fi'),
        const GameFact(Icons.smart_toy_rounded, 'Practice with bots'),
      ],
      buttons: [
        GameButton(
          label: 'Create Room',
          icon: Icons.add_circle_rounded,
          onPressed: () => context.push(AppRoutes.createRoom),
        ),
        GameButton(
          label: 'Join Room',
          icon: Icons.login_rounded,
          style: GameButtonStyle.sunshine,
          onPressed: () => context.push(AppRoutes.joinRoom),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.howToPlay),
    );
  }
}
