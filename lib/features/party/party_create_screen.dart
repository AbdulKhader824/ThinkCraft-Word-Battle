import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/game_text_field.dart';
import '../../models/party_room.dart';
import '../../models/room.dart';
import '../../services/game_service.dart';
import '../../services/party/party_providers.dart';
import '../../services/profile_store.dart';
import '../../services/rules/room_input_rules.dart';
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
                  PlainNumberPicker(
                    label: 'How many players?',
                    options: [
                      for (
                        var count = PartyRoom.minPlayers;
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
            if (_online)
              const OnlineModeNote()
            else
              const NearbyModeNote(
                text:
                    'Friends join on the same Wi-Fi, or turn on your hotspot '
                    'and let them connect to it. Then they type the room '
                    'code and tap Join.',
              ),
          ],
        ),
      ),
    );
  }
}
