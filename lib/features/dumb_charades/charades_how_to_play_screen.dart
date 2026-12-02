import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';

/// The rules of Dumb Charades, in a few short cards.
class CharadesHowToPlayScreen extends StatelessWidget {
  const CharadesHowToPlayScreen({super.key});

  static const _steps = [
    (
      Icons.groups_rounded,
      AppColors.sky,
      'Make two teams',
      "Type everyone's name and split into Team Mango and Team Coconut. "
          'One phone gets passed around.',
    ),
    (
      Icons.visibility_rounded,
      AppColors.peach,
      'Only the actor looks',
      'The phone goes to an actor, who secretly sees a Malayalam movie. '
          "Don't know it? Swap it, up to 2 times.",
    ),
    (
      Icons.theater_comedy_rounded,
      AppColors.lavender,
      'Act it out',
      'No talking and no mouthing words! Show how many words with your '
          'fingers, then act it out while your team guesses.',
    ),
    (
      Icons.timer_rounded,
      AppColors.mint,
      'Beat the clock',
      'Guessed it? Tap Got it! The quicker, the more points: 3 in the '
          'first third of the time, then 2, then 1.',
    ),
    (
      Icons.emoji_events_rounded,
      AppColors.sunshine,
      'Win',
      'Teams take turns, and everyone gets to act. The team with the most '
          'points wins, and the Best Actor gets a prize.',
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
