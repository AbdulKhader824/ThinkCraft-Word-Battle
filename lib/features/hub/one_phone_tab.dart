import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../services/sound_service.dart';
import 'game_catalog.dart';
import 'game_grid.dart';

/// The One Phone tab: games for one phone passed around the group, with no
/// room to make.
class OnePhoneTab extends StatelessWidget {
  const OnePhoneTab({super.key});

  static const title = 'One Phone';
  static const pitch = 'Pass one phone around. No room needed.';

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      children: [
        Entrance(child: Text(title, style: AppText.title)),
        const SizedBox(height: AppSpacing.xxs),
        Entrance(index: 1, child: Text(pitch, style: AppText.body)),
        const SizedBox(height: AppSpacing.md),
        Entrance(
          index: 2,
          child: GameGrid(
            games: GameCatalog.onePhoneGames,
            onOpen: (game) {
              final route = game.route;
              if (route == null) return;
              playSoundFrom(context, GameSound.tap);
              context.push(route);
            },
          ),
        ),
      ],
    );
  }
}
