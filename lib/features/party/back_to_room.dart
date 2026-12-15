import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/game_button.dart';
import '../../services/party/party_providers.dart';

/// Whether this phone's game was started from a Party Room, so its end
/// leads back to the room rather than home.
bool playingInParty(WidgetRef ref) =>
    ref.watch(partyRoomProvider)?.isPlaying ?? false;

/// Ends a game played in a Party Room: everyone goes back to the room to
/// pick the next one. On the host's phone it ends the game for everyone.
class BackToRoomButton extends ConsumerWidget {
  const BackToRoomButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return GameButton(
      key: const ValueKey('back-to-room'),
      label: 'Back to Room',
      icon: Icons.meeting_room_rounded,
      compact: true,
      onPressed: () => ref.read(partyServiceProvider).backToRoom(),
    );
  }
}
