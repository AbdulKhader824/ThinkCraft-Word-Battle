import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_text.dart';
import 'entrance.dart';
import 'game_button.dart';
import 'game_screen.dart';
import 'mascot.dart';

/// Every game's own start screen, opened from its card in the hub, laid out
/// the same way so nothing moves from game to game: the name at the top,
/// Tilo and the words below it, and the buttons pinned at the bottom, with
/// How to Play always last.
class GameStartScreen extends StatelessWidget {
  const GameStartScreen({
    super.key,
    required this.title,
    required this.onBack,
    required this.tagline,
    this.note,
    required this.buttons,
    required this.onHowToPlay,
  });

  final String title;
  final VoidCallback onBack;
  final String tagline;

  /// Who plays and how, in smaller words under the [tagline].
  final String? note;

  /// The main buttons, such as Create Room and Join Room, or Play.
  final List<Widget> buttons;
  final VoidCallback onHowToPlay;

  /// The buttons arrive one after another, after Tilo.
  static const _step = Duration(milliseconds: 80);

  @override
  Widget build(BuildContext context) {
    final note = this.note;
    return GameScreen(
      title: title,
      onBack: onBack,
      alignTop: true,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Entrance(
            fromScale: 0.6,
            child: Center(child: Mascot(size: 150)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Entrance(
            index: 1,
            step: _step,
            child: Text(
              tagline,
              textAlign: TextAlign.center,
              style: AppText.heading,
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Entrance(
              index: 1,
              step: _step,
              child: Text(
                note,
                textAlign: TextAlign.center,
                style: AppText.bodySmall,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
