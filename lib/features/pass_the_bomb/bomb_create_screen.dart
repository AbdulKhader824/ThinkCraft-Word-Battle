import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/game_text_field.dart';
import '../../models/bomb_room.dart';
import '../../models/room.dart';
import '../../services/game_service.dart';
import '../../services/pass_the_bomb/bomb_providers.dart';
import '../../services/profile_store.dart';
import '../../services/rules/room_input_rules.dart';
import '../lobby/room_form_widgets.dart';

/// Opens a Pass the Bomb room on this phone, for friends nearby or online.
class BombCreateScreen extends ConsumerStatefulWidget {
  const BombCreateScreen({super.key});

  @override
  ConsumerState<BombCreateScreen> createState() => _BombCreateScreenState();
}

class _BombCreateScreenState extends ConsumerState<BombCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: ref.read(profileProvider).name,
  );
  int _playerCount = 4;
  int _lives = BombSettings.defaultLives;
  PuzzleLevel _level = PuzzleLevel.easy;
  bool _creating = false;

  /// Friends nearby or online. Bots can't hold a bomb, so no practice.
  RoomMode _mode = RoomMode.nearby;

  bool get _online => _mode == RoomMode.online;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Remembers the name, then opens the room. The router moves to the
  /// lobby by itself, because the game's phase has changed.
  Future<void> _submit() async {
    if (_creating || !_formKey.currentState!.validate()) return;

    final name = RoomInputRules.cleanName(_nameController.text);
    final profile = ref.read(profileProvider).copyWith(name: name);
    await ref.read(profileProvider.notifier).save(profile);
    setState(() => _creating = true);
    try {
      await ref
          .read(bombServiceProvider)
          .createRoom(
            playerName: name,
            avatarIndex: profile.avatarIndex,
            capacity: _playerCount,
            settings: BombSettings(lives: _lives, level: _level),
            online: _online,
          );
    } on JoinRefused catch (error) {
      if (mounted) {
        await showGameMessage(
          context,
          title: "Couldn't open the room",
          message: error.message,
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameScreen(
      title: 'Create Room',
      onBack: () => goBackOrHome(context),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_creating && _online) ...[
            const OnlineConnectingNote(),
            const SizedBox(height: AppSpacing.sm),
          ],
          GameButton(
            label: _creating ? 'Opening...' : 'Create Room',
            icon: Icons.add_circle_rounded,
            onPressed: _creating ? null : _submit,
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GameCard(
              sticker: SvgPicture.asset(AppAssets.pencil, width: 56),
              foldedCorner: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GameTextField(
                    label: 'Your name',
                    hint: 'Type your name',
                    controller: _nameController,
                    validator: RoomInputRules.validateName,
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(
                        RoomInputRules.maxNameLength,
                      ),
                    ],
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  RoomModePicker(
                    selected: _mode,
                    allowPractice: false,
                    onChanged: (mode) => setState(() => _mode = mode),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  NumberPicker(
                    label: 'How many players?',
                    options: [
                      for (
                        var count = BombRoom.minPlayers;
                        count <= RoomInputRules.maxPlayers;
                        count++
                      )
                        count,
                    ],
                    selected: _playerCount,
                    onChanged: (count) => setState(() => _playerCount = count),
                    keyPrefix: 'player-count',
                    unit: 'players',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            GameCard(
              sticker: SvgPicture.asset(AppAssets.star, width: 44),
              foldedCorner: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  NumberPicker(
                    label: 'How many lives each?',
                    options: BombSettings.livesOptions,
                    selected: _lives,
                    onChanged: (lives) => setState(() => _lives = lives),
                    keyPrefix: 'lives',
                    unit: 'lives',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('How hard are the puzzles?', style: AppText.label),
                  const SizedBox(height: AppSpacing.xs),
                  for (final level in PuzzleLevel.values) ...[
                    _LevelOption(
                      key: ValueKey('level-${level.name}'),
                      level: level,
                      selected: level == _level,
                      onTap: () => setState(() => _level = level),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_online) const OnlineModeNote() else const NearbyModeNote(),
          ],
        ),
      ),
    );
  }
}

class _LevelOption extends StatelessWidget {
  const _LevelOption({
    super.key,
    required this.level,
    required this.selected,
    required this.onTap,
  });

  final PuzzleLevel level;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      selected: selected,
      label: '${level.label}. ${level.detail}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.mint : AppColors.background,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.navy : AppColors.outline,
                width: selected ? 3 : 2,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(level.label, style: AppText.label),
                      Text(level.detail, style: AppText.bodySmall),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.navy,
                    size: 28,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
