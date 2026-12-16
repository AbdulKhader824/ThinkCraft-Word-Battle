import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// Guess the Drawing's rules, as pictures first.
class DrawingHowToPlayScreen extends StatelessWidget {
  const DrawingHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Meet in a Party Room'),
        RuleStep(Icons.style_rounded, AppColors.peach, 'Pick 1 of 3 words'),
        RuleStep(Icons.brush_rounded, AppColors.mint, 'Draw it. No letters!'),
        RuleStep(
          Icons.keyboard_rounded,
          AppColors.lavender,
          'Everyone races to guess',
        ),
        RuleStep(
          Icons.emoji_events_rounded,
          AppColors.sunshine,
          'Fastest guess wins most',
        ),
      ],
      scores: const [
        RuleScore(Icons.looks_one_rounded, 'First right guess', '10 + ⭐'),
        RuleScore(
          Icons.format_list_numbered_rounded,
          'Next right guesses',
          '8, 6, 5, 4, 3',
        ),
        RuleScore(Icons.brush_rounded, 'Drawer, for each right guess', '+3'),
        RuleScore(
          Icons.celebration_rounded,
          'Drawer, if everyone gets it',
          '+2',
        ),
      ],
      details: const [
        RuleDetail(
          'Get together',
          'Meet in a Party Room, nearby (same Wi-Fi or the host\'s hotspot) or online, with 2 to 8 players. The host picks Guess the Drawing.',
        ),
        RuleDetail(
          'Pick a word',
          'On your turn you get three words. Pick one. Only you can see it!',
        ),
        RuleDetail(
          'Draw it',
          'Draw the word on your phone. Everyone sees your drawing as you draw. No letters or numbers!',
        ),
        RuleDetail(
          'Guess fast',
          'Type your guesses. "So close!" means you are one letter off. Letters of the word appear as time runs out.',
        ),
        RuleDetail(
          'Win points',
          'The first right guess gets 10 points and a star, then 8, 6, 5, 4 and 3. The drawer gets 3 for each player who guesses it, and 2 more if everyone does.',
        ),
      ],
    );
  }
}
