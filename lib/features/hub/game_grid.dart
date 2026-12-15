import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import 'game_catalog.dart';

/// Games as picture tiles, two to a row. Used on both hub tabs, and later
/// to pick a game inside a Party Room.
class GameGrid extends StatelessWidget {
  const GameGrid({super.key, required this.games, required this.onOpen});

  final List<GameInfo> games;
  final ValueChanged<GameInfo> onOpen;

  @override
  Widget build(BuildContext context) {
    // Rows are built by hand rather than with a GridView, so each tile
    // keeps its 3:4 shape and the grid sits inside the tab's own scroll.
    return Column(
      children: [
        for (var row = 0; row < games.length; row += 2) ...[
          if (row > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: GameTile(game: games[row], onTap: onOpen),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: row + 1 < games.length
                    ? GameTile(game: games[row + 1], onTap: onOpen)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// One game: its picture in a navy frame, with its name on a cream band
/// across the bottom.
class GameTile extends StatelessWidget {
  const GameTile({super.key, required this.game, required this.onTap});

  final GameInfo game;
  final ValueChanged<GameInfo> onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.card);

    return Semantics(
      button: true,
      label: game.name,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 3 / 4,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: AppColors.navy.withValues(alpha: 0.16),
                blurRadius: AppSpacing.sm,
                offset: const Offset(0, AppSpacing.xxs),
              ),
            ],
          ),
          position: DecorationPosition.background,
          child: Material(
            key: ValueKey('game-${game.id}'),
            color: AppColors.cream,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: const BorderSide(color: AppColors.navy, width: 2.5),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onTap(game),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: LayoutBuilder(
                      // Decoded at the tile's real size, so it stays sharp
                      // without wasting memory on a full-size picture.
                      builder: (context, box) => Image.asset(
                        game.picture,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        excludeFromSemantics: true,
                        filterQuality: FilterQuality.medium,
                        cacheWidth:
                            (box.maxWidth *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                      ),
                    ),
                  ),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.cream,
                      border: Border(
                        top: BorderSide(color: AppColors.navy, width: 2.5),
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                      vertical: AppSpacing.xs,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(game.name, maxLines: 1, style: AppText.label),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
