import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_screen.dart';
import '../../models/party_room.dart';
import '../../models/room.dart';
import '../../services/game_service.dart';
import '../../services/party/party_providers.dart';
import '../../services/profile_store.dart';
import '../../services/rules/room_input_rules.dart';
import '../../services/sound_service.dart';
import '../../core/widgets/player_avatar.dart';
import '../lobby/room_form_widgets.dart';

/// Opens a Party Room on this phone, for friends nearby or online. The
/// games are picked inside the room, so this only asks who is coming.
class PartyCreateScreen extends ConsumerStatefulWidget {
  const PartyCreateScreen({super.key});

  @override
  ConsumerState<PartyCreateScreen> createState() => _PartyCreateScreenState();
}

class _PartyCreateScreenState extends ConsumerState<PartyCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: ref.read(profileProvider).name,
  );
  int _playerCount = 4;
  RoomMode _mode = RoomMode.nearby;
  bool _creating = false;

  bool get _online => _mode == RoomMode.online;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  /// Remembers the name, then opens the room. The router moves to the
  /// lobby by itself once the room exists.
  Future<void> _submit() async {
    if (_creating || !_formKey.currentState!.validate()) return;

    final name = RoomInputRules.cleanName(_nameController.text);
    final profile = ref.read(profileProvider).copyWith(name: name);
    await ref.read(profileProvider.notifier).save(profile);
    setState(() => _creating = true);
    try {
      await ref
          .read(partyServiceProvider)
          .createRoom(
            playerName: name,
            avatarIndex: profile.avatarIndex,
            capacity: _playerCount,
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
      title: 'Create Party Room',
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
            icon: Icons.celebration_rounded,
            onPressed: _creating ? null : _submit,
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _WhiteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Your name', style: AppText.label),
                  const SizedBox(height: AppSpacing.xs),
                  _NameField(
                    controller: _nameController,
                    avatarIndex: ref.watch(profileProvider).avatarIndex,
                    onSubmitted: _submit,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text('Who are you playing with?', style: AppText.label),
                  const SizedBox(height: AppSpacing.xs),
                  for (final (mode, icon, title, detail) in _modes) ...[
                    _ModeOption(
                      key: ValueKey('mode-${mode.name}'),
                      icon: icon,
                      title: title,
                      detail: detail,
                      selected: _mode == mode,
                      onTap: () {
                        if (_mode == mode) return;
                        playSoundFrom(context, GameSound.select);
                        setState(() => _mode = mode);
                      },
                    ),
                    const SizedBox(height: AppSpacing.xs),
                  ],
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: Text('How many players?', style: AppText.label),
                      ),
                      _CountPill(count: _playerCount),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _CountGrid(
                    selected: _playerCount,
                    onChanged: (count) {
                      playSoundFrom(context, GameSound.select);
                      setState(() => _playerCount = count);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            _InfoNote(online: _online),
          ],
        ),
      ),
    );
  }
}

const _modes = [
  (
    RoomMode.nearby,
    Icons.wifi_rounded,
    'Friends nearby',
    'Same Wi-Fi or your hotspot',
  ),
  (
    RoomMode.online,
    Icons.public_rounded,
    'Friends online',
    'Anywhere, with internet',
  ),
];

/// A plain white card with soft corners and a light shadow.
class _WhiteCard extends StatelessWidget {
  const _WhiteCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.10),
            blurRadius: AppSpacing.md,
            offset: const Offset(0, AppSpacing.xxs),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// The name box, with the player's character at its start.
class _NameField extends StatelessWidget {
  const _NameField({
    required this.controller,
    required this.avatarIndex,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final int avatarIndex;
  final VoidCallback onSubmitted;

  OutlineInputBorder _border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.small),
    borderSide: BorderSide(color: color, width: width),
  );

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      validator: RoomInputRules.validateName,
      textCapitalization: TextCapitalization.words,
      textInputAction: TextInputAction.done,
      autocorrect: false,
      enableSuggestions: false,
      inputFormatters: [
        LengthLimitingTextInputFormatter(RoomInputRules.maxNameLength),
      ],
      onFieldSubmitted: (_) => onSubmitted(),
      style: AppText.input,
      decoration: InputDecoration(
        hintText: 'Type your name',
        hintStyle: AppText.input.copyWith(color: AppColors.navySoft),
        errorStyle: AppText.bodySmall.copyWith(color: AppColors.invalid),
        errorMaxLines: 2,
        filled: true,
        fillColor: AppColors.background,
        prefixIcon: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: PlayerAvatar(index: avatarIndex, size: 40),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        enabledBorder: _border(AppColors.outline, 2),
        focusedBorder: _border(AppColors.navy, 2.5),
        errorBorder: _border(AppColors.invalid, 2),
        focusedErrorBorder: _border(AppColors.invalid, 2.5),
      ),
    );
  }
}

/// One way to play: an icon in a circle, its name and a line about it.
/// The chosen one is tinted mint with a check.
class _ModeOption extends StatelessWidget {
  const _ModeOption({
    super.key,
    required this.icon,
    required this.title,
    required this.detail,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $detail',
      excludeSemantics: true,
      child: Material(
        color: selected
            ? AppColors.mint.withValues(alpha: 0.22)
            : AppColors.background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? AppColors.mintDeep : AppColors.outline,
            width: selected ? 2.5 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: selected
                        ? AppColors.mint
                        : AppColors.outline,
                    child: Icon(icon, color: AppColors.navy, size: 22),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: AppText.label),
                        Text(detail, style: AppText.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? AppColors.mintDeep : AppColors.outline,
                    size: 28,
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

class _CountPill extends StatelessWidget {
  const _CountPill({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text('$count players', style: AppText.bodySmall),
    );
  }
}

/// Room sizes as flat tiles, four to a row. The chosen one is mint with a
/// darker lip, like the main buttons.
class _CountGrid extends StatelessWidget {
  const _CountGrid({required this.selected, required this.onChanged});

  final int selected;
  final ValueChanged<int> onChanged;

  static const _perRow = 4;

  @override
  Widget build(BuildContext context) {
    final counts = [
      for (
        var count = PartyRoom.minPlayers;
        count <= RoomInputRules.maxPlayers;
        count++
      )
        count,
    ];
    return Column(
      children: [
        for (var start = 0; start < counts.length; start += _perRow) ...[
          if (start > 0) const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              for (var i = start; i < start + _perRow; i++) ...[
                if (i > start) const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: i < counts.length
                      ? _CountTile(
                          count: counts[i],
                          selected: counts[i] == selected,
                          onTap: () => onChanged(counts[i]),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _CountTile extends StatelessWidget {
  const _CountTile({
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      selected: selected,
      label: '$count players',
      excludeSemantics: true,
      child: Container(
        key: ValueKey('player-count-$count'),
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: selected
              ? const [
                  BoxShadow(color: AppColors.mintDeep, offset: Offset(0, 4)),
                ]
              : null,
        ),
        margin: EdgeInsets.only(bottom: selected ? 0 : 4),
        child: Material(
          color: selected ? AppColors.mint : AppColors.background,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected
                ? BorderSide.none
                : const BorderSide(color: AppColors.outline, width: 1.5),
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox(
              height: AppSizes.minTapTarget,
              child: Center(
                child: Text(
                  '$count',
                  style: AppText.heading,
                  textScaler: TextScaler.noScaling,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How friends get in, for the chosen way to play.
class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.online});

  final bool online;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.sky.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.sky.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            online ? Icons.public_rounded : Icons.wifi_rounded,
            color: AppColors.navy,
            size: 26,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              online
                  ? 'Share your 6-letter room code. Friends join from '
                        'anywhere with internet.'
                  : 'Friends join on the same Wi-Fi, or turn on your '
                        'hotspot and let them connect to it. Then they type '
                        'the room code and tap Join.',
              style: AppText.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
