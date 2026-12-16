import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';
import '../../core/widgets/letter_badge.dart';

/// Word Battle's rules, as pictures first.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.mint, 'Meet in a Party Room'),
        RuleStep(
          Icons.abc_rounded,
          AppColors.sky,
          'Get a letter',
          picture: LetterBadge(letter: 'M', size: 40),
        ),
        RuleStep(
          Icons.edit_rounded,
          AppColors.sunshine,
          'A word for each category',
        ),
        RuleStep(
          Icons.how_to_vote_rounded,
          AppColors.lavender,
          'Vote: correct or not?',
        ),
        RuleStep(Icons.emoji_events_rounded, AppColors.coral, 'Score points'),
      ],
      scores: const [
        RuleScore(Icons.star_rounded, 'Only you thought of it', '10'),
        RuleScore(Icons.people_rounded, 'Shared with 1 friend', '5 each'),
        RuleScore(
          Icons.block_rounded,
          'Wrong or empty',
          '0',
          colour: AppColors.disabled,
        ),
        RuleScore(Icons.thumb_up_rounded, 'Voted with most players', '+1'),
        RuleScore(
          Icons.thumb_down_rounded,
          'Voted against them',
          '-1',
          colour: AppColors.coral,
        ),
      ],
      tip: 'Unusual answers score more, because nobody else thinks of them!',
      details: const [
        RuleDetail(
          'Get together',
          'Meet in a Party Room with 2 to 8 players, and the host picks Word Battle: how many rounds, the timer and which categories. Or practise on your own with bots, from the Party Room tab.',
        ),
        RuleDetail(
          'Pick a letter',
          'One player picks a letter. Everyone gets the same one.',
        ),
        RuleDetail(
          'Think fast!',
          'The host picks a timer of 30, 60 or 90 seconds. Before it runs out, write a word for each category, like an animal or a food, that starts with the letter.',
        ),
        RuleDetail(
          'Vote',
          'Answers have no names on them. Tap Correct if it\'s right, or Incorrect if it isn\'t.',
        ),
        RuleDetail(
          'Score points',
          'Only you thought of it: 10 points. Shared with 1 friend: 5 each. Wrong or empty: 0. Vote with most players: +1. Vote against them: -1.',
        ),
      ],
    );
  }
}
