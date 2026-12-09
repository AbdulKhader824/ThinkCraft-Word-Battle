import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text.dart';
import 'entrance.dart';
import 'game_button.dart';
import 'game_screen.dart';

/// A quick fact on a game's start screen, such as "3-8 players".
class GameFact {
  const GameFact(this.icon, this.label);

  final IconData icon;
  final String label;
}

/// Every game's own start screen, opened from its card in the hub, laid out
/// the same way so nothing moves from game to game: the name at the top,
/// the buttons pinned at the bottom (How to Play always last), and between
/// them the game's picture, which grows to fill whatever room the phone
/// has, its tagline and a few quick facts.
class GameStartScreen extends StatelessWidget {
  const GameStartScreen({
    super.key,
    required this.title,
    required this.onBack,
    required this.picture,
    required this.tagline,
    required this.facts,
    required this.buttons,
    required this.onHowToPlay,
  });

  final String title;
  final VoidCallback onBack;

  /// The game's card picture from the hub, 3:4.
  final String picture;
  final String tagline;
  final List<GameFact> facts;

  /// The main buttons, such as Create Room and Join Room, or Play.
  final List<Widget> buttons;
  final VoidCallback onHowToPlay;

  /// The buttons arrive one after another.
  static const _step = Duration(milliseconds: 80);

  /// The picture never gets smaller than this. Below it, on a very short
  /// screen or with very large text, the middle scrolls instead.
  static const _smallestPicture = 80.0;

  @override
  Widget build(BuildContext context) {
    return GameScreen(
      title: title,
      onBack: onBack,
      scrolls: false,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, button) in buttons.indexed) ...[
            Entrance(index: index, step: _step, child: button),
            const SizedBox(height: AppSpacing.md),
          ],
          Entrance(
            index: buttons.length,
            step: _step,
            child: GameButton(
              label: 'How to Play',
              icon: Icons.menu_book_rounded,
              style: GameButtonStyle.lavender,
              compact: true,
              onPressed: onHowToPlay,
            ),
          ),
        ],
      ),
      // The middle fills the space between the name and the buttons, with
      // the picture taking what the words don't need. If even the smallest
      // picture and the words don't fit, it scrolls instead.
      child: CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _MeasuredAs(
                    height: _smallestPicture,
                    child: _picture(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                ..._words(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _picture() {
    return Entrance(
      fromScale: 0.8,
      child: Center(
        child: AspectRatio(
          aspectRatio: 3 / 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x401B2A5B),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.card - 4),
              child: Image.asset(
                picture,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _words() {
    return [
      Entrance(
        index: 1,
        step: _step,
        child: Text(
          tagline,
          textAlign: TextAlign.center,
          style: AppText.heading,
        ),
      ),
      const SizedBox(height: AppSpacing.sm),
      Entrance(
        index: 1,
        step: _step,
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [for (final fact in facts) _FactChip(fact)],
        ),
      ),
    ];
  }
}

class _FactChip extends StatelessWidget {
  const _FactChip(this.fact);

  final GameFact fact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.creamFold, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(fact.icon, size: 18, color: AppColors.navy),
            const SizedBox(width: AppSpacing.xxs),
            Flexible(child: Text(fact.label, style: AppText.bodySmall)),
          ],
        ),
      ),
    );
  }
}

/// Tells the layout its [child] needs only [height], while letting it fill
/// any room it is given. The scrolling middle measures its parts to decide
/// whether everything fits; a 3:4 picture would otherwise ask for its full
/// width's worth of height.
class _MeasuredAs extends SingleChildRenderObjectWidget {
  const _MeasuredAs({required this.height, super.child});

  final double height;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasuredAs(height);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasuredAs render) {
    render.height = height;
  }
}

class _RenderMeasuredAs extends RenderProxyBox {
  _RenderMeasuredAs(this._height);

  double _height;
  set height(double value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicHeight(double width) => _height;

  @override
  double computeMaxIntrinsicHeight(double width) => _height;
}
