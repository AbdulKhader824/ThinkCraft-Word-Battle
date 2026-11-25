import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';

/// The rules of Pass the Bomb, in a few short cards.
class BombHowToPlayScreen extends StatelessWidget {
  const BombHowToPlayScreen({super.key});

  static const _steps = [
    (
      Icons.groups_rounded,
      AppColors.sky,
      'Get together',
      'The host creates a room, nearby or online, and 1 to 7 friends tap '
          'Join Room.',
    ),
    (
      Icons.local_fire_department_rounded,
      AppColors.peach,
      'The bomb is lit',
      'One player gets the bomb. Nobody knows when it will go off, not even '
          'the host!',
    ),
    (
      Icons.lightbulb_rounded,
      AppColors.sunshine,
      'Solve to pass',
      'Holding the bomb? Solve the quick puzzle to pass it to someone else. '
          'A wrong answer stops you for 2 seconds.',
    ),
    (
      Icons.heart_broken_rounded,
      AppColors.coral,
      'Boom!',
      'Whoever holds the bomb when it goes off loses a life. No lives left, '
          'and you are out.',
    ),
    (
      Icons.emoji_events_rounded,
      AppColors.mint,
      'Last one standing',
      'The bomb keeps going until only one player is left. They win!',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return GameScreen(
      title: 'How to Play',
      onBack: () => goBackOrHome(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (icon, colour, title, text))
              in _steps.indexed) ...[
            Entrance(
              index: index,
              child: GameCard(
                color: colour,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: AppColors.navy, size: 36),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${index + 1}. $title', style: AppText.heading),
                          const SizedBox(height: AppSpacing.xxs),
                          Text(text, style: AppText.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
    );
  }
}
