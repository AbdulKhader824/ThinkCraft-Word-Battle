import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_start_screen.dart';

/// Dumb Charades' own start screen, opened from its card in the hub.
class CharadesHomeScreen extends StatelessWidget {
  const CharadesHomeScreen({super.key});

  static const tagline = 'Act out Malayalam movie titles before time runs out.';

  @override
  Widget build(BuildContext context) {
    return GameStartScreen(
      title: 'Dumb Charades',
      onBack: () => goBackOrHome(context),
      tagline: tagline,
      note: 'One phone, two teams, no talking! 4 to 16 players.',
      buttons: [
        GameButton(
          label: 'Play',
          icon: Icons.play_arrow_rounded,
          onPressed: () => context.push(AppRoutes.charadesSetup),
        ),
      ],
      onHowToPlay: () => context.push(AppRoutes.charadesHowToPlay),
    );
  }
}
