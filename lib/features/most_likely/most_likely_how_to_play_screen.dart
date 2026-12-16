import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// Most Likely To...'s rules, as pictures first.
class MostLikelyHowToPlayScreen extends StatelessWidget {
  const MostLikelyHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Meet in a Party Room'),
        RuleStep(Icons.help_rounded, AppColors.peach, 'Read the question'),
        RuleStep(
          Icons.how_to_vote_rounded,
          AppColors.lavender,
          'Vote in secret',
        ),
        RuleStep(
          Icons.bar_chart_rounded,
          AppColors.mint,
          'See who got the most',
        ),
        RuleStep(
          Icons.psychology_rounded,
          AppColors.sunshine,
          'Guessed the crowd? +1',
        ),
      ],
      scores: const [
        RuleScore(Icons.psychology_rounded, 'You voted for the top pick', '+1'),
        RuleScore(Icons.balance_rounded, 'A tie: voted for any of them', '+1'),
        RuleScore(
          Icons.visibility_off_rounded,
          'Who voted for whom',
          'Secret',
          colour: AppColors.sky,
        ),
      ],
      details: const [
        RuleDetail(
          'Get together',
          'Meet in a Party Room with 3 to 8 players, and the host picks Most Likely To...',
        ),
        RuleDetail(
          'Read the question',
          'Like "Who is most likely to live on Mars?" Think about your friends... or yourself!',
        ),
        RuleDetail(
          'Vote in secret',
          'Tap a face and lock it in. You can vote for yourself. Nobody ever sees who voted for whom.',
        ),
        RuleDetail(
          'See the result',
          'Everyone sees how many votes each player got, and a crown on who is most likely.',
        ),
        RuleDetail(
          'Read the room',
          'Voted for the player who got the most votes? You win 1 point. The best mind reader wins the game!',
        ),
      ],
    );
  }
}
