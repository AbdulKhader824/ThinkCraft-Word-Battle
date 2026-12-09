import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// Pass the Bomb's rules, as pictures first.
class BombHowToPlayScreen extends StatelessWidget {
  const BombHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Make or join a room'),
        RuleStep(
          Icons.local_fire_department_rounded,
          AppColors.peach,
          'Someone gets the bomb',
        ),
        RuleStep(
          Icons.lightbulb_rounded,
          AppColors.sunshine,
          'Solve a puzzle to pass it',
        ),
        RuleStep(
          Icons.heart_broken_rounded,
          AppColors.coral,
          'Boom! Holder loses a life',
        ),
        RuleStep(
          Icons.emoji_events_rounded,
          AppColors.mint,
          'Last one standing wins',
        ),
      ],
      scoresTitle: 'What happens',
      scores: const [
        RuleScore(Icons.check_circle_rounded, 'Right answer', 'Pass it!'),
        RuleScore(
          Icons.cancel_rounded,
          'Wrong answer',
          'Wait 2s',
          colour: AppColors.sunshine,
        ),
        RuleScore(
          Icons.heart_broken_rounded,
          'Holding it at Boom',
          '-1 life',
          colour: AppColors.coral,
        ),
        RuleScore(
          Icons.block_rounded,
          'No lives left',
          'You\'re out',
          colour: AppColors.coral,
        ),
      ],
      details: const [
        RuleDetail(
          'Get together',
          'The host creates a room, nearby or online, and 1 to 7 friends tap Join Room.',
        ),
        RuleDetail(
          'The bomb is lit',
          'One player gets the bomb. Nobody knows when it will go off, not even the host!',
        ),
        RuleDetail(
          'Solve to pass',
          'Holding the bomb? Solve the quick puzzle to pass it to someone else. A wrong answer stops you for 2 seconds.',
        ),
        RuleDetail(
          'Boom!',
          'Whoever holds the bomb when it goes off loses a life. No lives left, and you are out.',
        ),
        RuleDetail(
          'Last one standing',
          'The bomb keeps going until only one player is left. They win!',
        ),
      ],
    );
  }
}
