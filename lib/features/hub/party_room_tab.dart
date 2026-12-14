import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';

/// The Party Room tab: one room for every game. Not built yet, so for now
/// it only says what's coming.
class PartyRoomTab extends StatelessWidget {
  const PartyRoomTab({super.key});

  static const title = 'Party Room';
  static const comingSoon =
      'One room for all your games. Invite friends once, then play game '
      'after game. Coming soon!';

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(AppAssets.pals, width: 220, excludeFromSemantics: true),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: AppText.title, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(comingSoon, style: AppText.body, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
