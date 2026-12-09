import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// Dumb Charades' rules, as pictures first.
class CharadesHowToPlayScreen extends StatelessWidget {
  const CharadesHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Make two teams'),
        RuleStep(
          Icons.visibility_rounded,
          AppColors.peach,
          'Only the actor sees the movie',
        ),
        RuleStep(
          Icons.theater_comedy_rounded,
          AppColors.lavender,
          'Act it out. No talking!',
        ),
        RuleStep(Icons.timer_rounded, AppColors.mint, 'Your team guesses fast'),
        RuleStep(
          Icons.emoji_events_rounded,
          AppColors.sunshine,
          'Most points wins',
        ),
      ],
      scores: const [
        RuleScore(Icons.bolt_rounded, 'Got it in the first third', '3'),
        RuleScore(Icons.timer_rounded, 'In the second third', '2'),
        RuleScore(Icons.hourglass_bottom_rounded, 'In the last third', '1'),
        RuleScore(
          Icons.block_rounded,
          'Give up or time\'s up',
          '0',
          colour: AppColors.disabled,
        ),
      ],
      details: const [
        RuleDetail(
          'Make two teams',
          'Type everyone\'s name and split into Team Mango and Team Coconut. One phone gets passed around.',
        ),
        RuleDetail(
          'Only the actor looks',
          'The phone goes to an actor, who secretly sees a Malayalam movie. Don\'t know it? Swap it, up to 2 times.',
        ),
        RuleDetail(
          'Act it out',
          'No talking and no mouthing words! Show how many words with your fingers, then act it out while your team guesses.',
        ),
        RuleDetail(
          'Beat the clock',
          'Guessed it? Tap Got it! The quicker, the more points: 3 in the first third of the time, then 2, then 1.',
        ),
        RuleDetail(
          'Win',
          'Teams take turns, and everyone gets to act. The team with the most points wins, and the Best Actor gets a prize.',
        ),
      ],
    );
  }
}
