import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text.dart';
import 'entrance.dart';
import 'game_button.dart';
import 'game_card.dart';
import 'game_screen.dart';

/// One step of a game, shown as a picture with a few words.
class RuleStep {
  const RuleStep(this.icon, this.colour, this.caption, {this.picture});

  final IconData icon;
  final Color colour;

  /// A few words, never a sentence: most players only look at pictures.
  final String caption;

  /// Drawn in the circle instead of [icon], such as a letter tile.
  final Widget? picture;
}

/// A row of the points chart, such as "Only you" and "10".
class RuleScore {
  const RuleScore(
    this.icon,
    this.label,
    this.value, {
    this.colour = AppColors.mint,
  });

  final IconData icon;
  final String label;
  final String value;

  /// The value's badge: mint for points won, coral for points or lives lost.
  final Color colour;
}

/// The whole rules in words, for anyone who wants them.
class RuleDetail {
  const RuleDetail(this.title, this.text);

  final String title;
  final String text;
}

/// Every game's How to Play: the game as a strip of pictures joined by
/// arrows, a chart of how points work, and the full rules in words folded
/// away under a button, since most players never read them.
class RulesScreen extends StatefulWidget {
  const RulesScreen({
    super.key,
    required this.onBack,
    required this.steps,
    this.scoresTitle = 'Points',
    this.scores = const [],
    this.tip,
    required this.details,
  });

  final VoidCallback onBack;
  final List<RuleStep> steps;
  final String scoresTitle;
  final List<RuleScore> scores;
  final String? tip;
  final List<RuleDetail> details;

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  var _showDetails = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final tip = widget.tip;
    final details = _showDetails
        ? Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: _Details(widget.details),
          )
        : const SizedBox(width: double.infinity);

    return GameScreen(
      title: 'How to Play',
      onBack: widget.onBack,
      alignTop: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameCard(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (index, step) in widget.steps.indexed) ...[
                  if (index > 0) const _Arrow(),
                  Entrance(
                    index: index,
                    child: _StepRow(number: index + 1, step: step),
                  ),
                ],
              ],
            ),
          ),
          if (widget.scores.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _ScoreChart(title: widget.scoresTitle, scores: widget.scores),
          ],
          if (tip != null) ...[
            const SizedBox(height: AppSpacing.md),
            _Tip(tip),
          ],
          const SizedBox(height: AppSpacing.md),
          GameButton(
            key: const ValueKey('full-rules'),
            label: _showDetails ? 'Hide full rules' : 'Full rules',
            icon: _showDetails
                ? Icons.expand_less_rounded
                : Icons.menu_book_rounded,
            style: GameButtonStyle.lavender,
            compact: true,
            onPressed: () => setState(() => _showDetails = !_showDetails),
          ),
          // Without motion it simply appears: AnimatedSize can't take a
          // zero duration.
          if (reduceMotion)
            details
          else
            AnimatedSize(
              duration: AppDurations.medium,
              alignment: Alignment.topCenter,
              child: details,
            ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.number, required this.step});

  final int number;
  final RuleStep step;

  static const size = 60.0;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox.square(
          dimension: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: step.colour,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.navy, width: 2.5),
                ),
                alignment: Alignment.center,
                child:
                    step.picture ??
                    Icon(step.icon, color: AppColors.navy, size: 32),
              ),
              Positioned(
                top: -4,
                left: -4,
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.navy,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: AppText.label.copyWith(color: Colors.white),
                    textScaler: TextScaler.noScaling,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(child: Text(step.caption, style: AppText.heading)),
      ],
    );
  }
}

/// The arrow from one step to the next, under the step circles.
class _Arrow extends StatelessWidget {
  const _Arrow();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: _StepRow.size,
        child: Icon(
          Icons.arrow_downward_rounded,
          color: AppColors.navySoft,
          size: 22,
        ),
      ),
    );
  }
}

class _ScoreChart extends StatelessWidget {
  const _ScoreChart({required this.title, required this.scores});

  final String title;
  final List<RuleScore> scores;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppText.heading),
          const SizedBox(height: AppSpacing.xs),
          for (final (index, score) in scores.indexed) ...[
            if (index > 0) const Divider(height: AppSpacing.md),
            Row(
              children: [
                Icon(score.icon, color: AppColors.navy, size: 26),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: Text(score.label, style: AppText.body)),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  constraints: const BoxConstraints(minWidth: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  decoration: BoxDecoration(
                    color: score.colour,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    score.value,
                    textAlign: TextAlign.center,
                    style: AppText.label,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      color: AppColors.navy,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          const Icon(
            Icons.lightbulb_rounded,
            color: AppColors.sunshine,
            size: 32,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              text,
              style: AppText.body.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details(this.details);

  final List<RuleDetail> details;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, detail) in details.indexed) ...[
            if (index > 0) const SizedBox(height: AppSpacing.sm),
            Text('${index + 1}. ${detail.title}', style: AppText.label),
            const SizedBox(height: AppSpacing.xxs),
            Text(detail.text, style: AppText.bodySmall),
          ],
        ],
      ),
    );
  }
}
