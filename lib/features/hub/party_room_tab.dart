import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_text_field.dart';
import '../../services/game_service.dart';
import '../../services/party/party_providers.dart';
import '../../services/profile_store.dart';
import '../../services/rules/room_input_rules.dart';
import '../../services/sound_service.dart';
import '../lobby/room_form_widgets.dart';
import '../party/name_dialog.dart';
import 'game_catalog.dart';
import 'game_grid.dart';

/// The Party Room tab: one room for every game where everyone plays on
/// their own phone. Create or join a room, then pick games inside it.
///
/// Picking games inside the room comes in a later phase; until then the
/// games below still open their own start screens.
class PartyRoomTab extends ConsumerStatefulWidget {
  const PartyRoomTab({super.key});

  static const title = 'Party Room';
  static const pitch =
      'One room for all your games. Invite friends once, then play game '
      'after game.';
  static const facts = 'Up to 8 players · One room code';

  @override
  ConsumerState<PartyRoomTab> createState() => _PartyRoomTabState();
}

class _PartyRoomTabState extends ConsumerState<PartyRoomTab> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _joining = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _create() {
    playSoundFrom(context, GameSound.tap);
    context.push(AppRoutes.partyCreate);
  }

  /// Joins the room with the typed code, nearby or online. The router
  /// moves to the room by itself once the host lets this phone in.
  Future<void> _join() async {
    FocusScope.of(context).unfocus();
    if (_joining || !(_form.currentState?.validate() ?? false)) return;

    var profile = ref.read(profileProvider);
    if (RoomInputRules.validateName(profile.name) != null) {
      final name = await showNameDialog(context);
      if (name == null || !mounted) return;
      profile = profile.copyWith(name: name);
      await ref.read(profileProvider.notifier).save(profile);
    }
    if (!mounted) return;
    setState(() => _joining = true);
    try {
      await ref
          .read(partyServiceProvider)
          .joinRoom(
            playerName: profile.name,
            avatarIndex: profile.avatarIndex,
            roomCode: _code.text,
          );
      _code.clear();
    } on JoinRefused catch (error) {
      if (mounted) {
        await showGameMessage(
          context,
          title: "Couldn't join",
          message: error.message,
        );
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  void _openGame(GameInfo game) {
    final route = game.route;
    if (route == null) return;
    playSoundFrom(context, GameSound.tap);
    context.push(route);
  }

  void _practice() {
    playSoundFrom(context, GameSound.tap);
    context.push(AppRoutes.createRoom);
  }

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
        Entrance(child: _Hero(onCreate: _create)),
        const SizedBox(height: AppSpacing.md),
        Entrance(
          index: 1,
          child: _JoinCard(
            formKey: _form,
            code: _code,
            joining: _joining,
            onJoin: _join,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Entrance(
          index: 2,
          child: Center(
            child: TextButton.icon(
              onPressed: _practice,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.navy,
                minimumSize: const Size(0, AppSizes.minTapTarget),
              ),
              icon: const Icon(Icons.smart_toy_rounded),
              label: Text(
                'Practice Word Battle with bots',
                style: AppText.bodySmall.copyWith(
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Entrance(
          index: 3,
          child: Text('Games to play together', style: AppText.heading),
        ),
        const SizedBox(height: AppSpacing.sm),
        Entrance(
          index: 4,
          child: GameGrid(games: GameCatalog.partyGames, onOpen: _openGame),
        ),
      ],
    );
  }
}

/// The pals, what a Party Room is, and Create Room.
class _Hero extends StatelessWidget {
  const _Hero({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          Container(
            height: 132,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: const RadialGradient(
                colors: [AppColors.sunshine, AppColors.peach],
                radius: 1.1,
              ),
              borderRadius: BorderRadius.circular(AppRadius.small),
              border: Border.all(color: AppColors.navy, width: 2.5),
            ),
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Image.asset(AppAssets.pals, excludeFromSemantics: true),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            PartyRoomTab.title,
            style: AppText.title,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            PartyRoomTab.pitch,
            style: AppText.body,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          const _FactPill(),
          const SizedBox(height: AppSpacing.md),
          GameButton(
            label: 'Create Room',
            icon: Icons.celebration_rounded,
            onPressed: onCreate,
          ),
        ],
      ),
    );
  }
}

class _FactPill extends StatelessWidget {
  const _FactPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.outline, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.groups_rounded, color: AppColors.navy, size: 20),
          const SizedBox(width: AppSpacing.xxs),
          Flexible(child: Text(PartyRoomTab.facts, style: AppText.bodySmall)),
        ],
      ),
    );
  }
}

/// "Have a room code?" with the code box and Join.
class _JoinCard extends StatelessWidget {
  const _JoinCard({
    required this.formKey,
    required this.code,
    required this.joining,
    required this.onJoin,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController code;
  final bool joining;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              children: [
                Text('Have a room code?', style: AppText.label),
                Text(
                  '${RoomInputRules.roomCodeLength} letters',
                  style: AppText.bodySmall.copyWith(color: AppColors.navySoft),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: GameTextField(
                    key: const ValueKey('party-code'),
                    hint: 'ABC234',
                    controller: code,
                    enabled: !joining,
                    validator: RoomInputRules.validateRoomCode,
                    textCapitalization: TextCapitalization.characters,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [RoomCodeFormatter()],
                    onSubmitted: (_) => onJoin(),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                SizedBox(
                  width: 112,
                  child: GameButton(
                    label: joining ? '...' : 'Join',
                    compact: true,
                    style: GameButtonStyle.sky,
                    onPressed: joining ? null : onJoin,
                  ),
                ),
              ],
            ),
            if (joining) ...[
              const SizedBox(height: AppSpacing.sm),
              const OnlineConnectingNote(
                text:
                    'Looking for the room... A room online can take up to a '
                    'minute the first time.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
