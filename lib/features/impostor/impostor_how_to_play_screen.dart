import 'package:flutter/material.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/rules_screen.dart';

/// The Impostor's rules, as pictures first.
class ImpostorHowToPlayScreen extends StatelessWidget {
  const ImpostorHowToPlayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return RulesScreen(
      onBack: () => goBackOrHome(context),
      steps: const [
        RuleStep(Icons.groups_rounded, AppColors.sky, 'Make or join a room'),
        RuleStep(
          Icons.touch_app_rounded,
          AppColors.peach,
          'Hold to see the secret word',
        ),
        RuleStep(
          Icons.record_voice_over_rounded,
          AppColors.mint,
          'Say one clue out loud',
        ),
        RuleStep(
          Icons.how_to_vote_rounded,
          AppColors.lavender,
          'Vote: who is the Impostor?',
        ),
        RuleStep(
          Icons.lightbulb_rounded,
          AppColors.coral,
          'Impostor guesses the word',
        ),
      ],
      scores: const [
        RuleScore(
          Icons.how_to_vote_rounded,
          'You voted for the Impostor',
          '+3',
        ),
        RuleScore(Icons.gavel_rounded, 'Impostor caught: everyone else', '+1'),
        RuleScore(Icons.masks_rounded, 'Impostor: each wrong vote', '+2'),
        RuleScore(Icons.visibility_off_rounded, 'Impostor not caught', '+3'),
        RuleScore(Icons.lightbulb_rounded, 'Impostor guesses the word', '+3'),
      ],
      details: const [
        RuleDetail(
          'Get together',
          'Sit together, or talk on a voice call when playing online. The host creates a room, nearby or online, and 2 to 7 friends tap Join Room.',
        ),
        RuleDetail(
          'See your word',
          'Hold the card to see the secret word. One player is the Impostor: they only see the topic, like Animals.',
        ),
        RuleDetail(
          'Give clues',
          'Take turns saying one clue out loud, then tap Done. Don\'t say the word! The Impostor has to bluff.',
        ),
        RuleDetail(
          'Vote',
          'Talk it over, then vote in secret for who you think the Impostor is. Most votes on them means they\'re caught.',
        ),
        RuleDetail(
          'Last chance',
          'Caught or not, the Impostor picks the word from six. A right guess wins 3 points.',
        ),
        RuleDetail(
          'Points',
          'Vote for the Impostor: 3 points, and 1 more for everyone if they\'re caught. The Impostor gets 2 for each player who voted for someone else, and 3 if not caught.',
        ),
      ],
    );
  }
}
