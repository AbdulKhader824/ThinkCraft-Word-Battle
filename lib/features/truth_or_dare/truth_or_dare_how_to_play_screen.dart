import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// Truth or Dare's rules, as pictures first.
class TruthOrDareHowToPlayScreen extends StatelessWidget {
  const TruthOrDareHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Type everyone\'s name'),
        RuleStep(
          Icons.autorenew_rounded,
          AppColors.peach,
          'Spin to pick a player',
        ),
        RuleStep(Icons.help_rounded, AppColors.lavender, 'Pick Truth or Dare'),
        RuleStep(
          Icons.check_circle_rounded,
          AppColors.mint,
          'Do it, or skip it',
        ),
        RuleStep(
          Icons.emoji_events_rounded,
          AppColors.sunshine,
          'Most points wins',
        ),
      ],
      scores: const [
        RuleScore(Icons.check_circle_rounded, 'Done', '+1'),
        RuleScore(
          Icons.heart_broken_rounded,
          'Skip',
          '-1 life',
          colour: AppColors.coral,
        ),
        RuleScore(
          Icons.favorite_rounded,
          'Lives each',
          '3',
          colour: AppColors.sky,
        ),
        RuleScore(
          Icons.block_rounded,
          '3 skips',
          'You\'re out',
          colour: AppColors.coral,
        ),
      ],
      details: const [
        RuleDetail(
          'Sit in a circle',
          'Type everyone\'s name. One phone gets passed around.',
        ),
        RuleDetail(
          'Spin',
          'The spinner picks a player. Everyone gets one turn each round.',
        ),
        RuleDetail(
          'Truth or Dare?',
          'Pick Truth to answer a question out loud, or Dare to do something funny. No swapping cards: the card you get is the one you play.',
        ),
        RuleDetail(
          'Done or Skip',
          'Did it? Tap Done for a point. Skip costs a life: everyone has 3, and after 3 skips you\'re out.',
        ),
        RuleDetail(
          'Win',
          'Most points wins. There are awards for the Bravest (most dares) and the Most Honest (most truths).',
        ),
      ],
    );
  }
}
