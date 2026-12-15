import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/title_3d.dart';
import '../../services/sound_service.dart';
import 'hub_tab_bar.dart';
import 'one_phone_tab.dart';
import 'party_room_tab.dart';

/// The PlayPals home: the header, then two tabs along the bottom. Party
/// Room has the games everyone plays on their own phone; One Phone has the
/// games for one phone passed around.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  /// The open tab, Party Room first.
  HubTab _tab = HubTab.partyRoom;

  void _openTab(HubTab tab) {
    if (tab == _tab) return;
    playSoundFrom(context, GameSound.tap);
    setState(() => _tab = tab);
  }

  void _openSettings() {
    playSoundFrom(context, GameSound.tap);
    context.push(AppRoutes.settings);
  }

  @override
  Widget build(BuildContext context) {
    // Back from One Phone returns to Party Room before leaving the app.
    return PopScope(
      canPop: _tab == HubTab.partyRoom,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = HubTab.partyRoom);
      },
      child: GameFrame(
        bottomBar: HubTabBar(tab: _tab, onSelected: _openTab),
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.md),
            Entrance(child: _Header(onSettings: _openSettings)),
            Expanded(
              child: IndexedStack(
                index: _tab.index,
                children: const [PartyRoomTab(), OnePhoneTab()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pals, the app's name and tagline, and the settings button.
class _Header extends StatelessWidget {
  const _Header({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          Image.asset(AppAssets.pals, height: 44, excludeFromSemantics: true),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Title3D(
                    AppStrings.appName,
                    style: AppText.title,
                    outlineWidth: 2.5,
                  ),
                ),
                Text(AppStrings.tagline, style: AppText.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            elevation: 1,
            child: IconButton(
              tooltip: 'Settings',
              iconSize: 28,
              constraints: const BoxConstraints(
                minWidth: AppSizes.minTapTarget,
                minHeight: AppSizes.minTapTarget,
              ),
              color: AppColors.navy,
              onPressed: onSettings,
              icon: const Icon(Icons.settings_rounded),
            ),
          ),
        ],
      ),
    );
  }
}
