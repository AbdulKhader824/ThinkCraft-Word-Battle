import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_screen.dart';
import '../../models/party_room.dart';
import '../../models/room.dart';
import '../../services/party/party_providers.dart';
import '../../services/share_service.dart';
import '../../services/sound_service.dart';
import '../lobby/lobby_screen.dart';

/// The Party Room: the code, who is here, and (from the next phase) the
/// game the host picks.
class PartyLobbyScreen extends ConsumerWidget {
  const PartyLobbyScreen({super.key});

  static const joinHint =
      'Friends open PlayPals, type this code under "Have a room code?" and '
      'tap Join.';

  /// Shown until picking a game arrives in the next phase.
  static const pickSoon = 'Picking a game comes soon!';

  static Future<void> confirmLeave(BuildContext context, WidgetRef ref) async {
    final service = ref.read(partyServiceProvider);
    final isHost = service.room?.playerOrNull(service.localPlayerId)?.isHost;
    final confirmed = await showGameConfirm(
      context,
      title: 'Leave the Party Room?',
      message: isHost == true
          ? 'You are the host, so the room closes for everyone.'
          : 'You can join again with the code.',
      confirmLabel: 'Leave Room',
      cancelLabel: 'Stay',
    );
    if (confirmed) await service.leaveRoom();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(partyRoomProvider);
    final service = ref.watch(partyServiceProvider);
    final myId = service.localPlayerId;
    ref.listen(partyRoomProvider, (previous, next) {
      // A pop for each friend who arrives.
      if ((next?.players.length ?? 0) > (previous?.players.length ?? 0) &&
          previous != null) {
        playSound(ref, GameSound.ready);
      }
    });
    final me = room?.playerOrNull(myId);
    if (room == null || myId == null || me == null) {
      return const SizedBox.shrink();
    }

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) confirmLeave(context, ref);
      },
      child: GameScreen(
        title: 'Party Room',
        onBack: () => confirmLeave(context, ref),
        bottom: _LobbyAction(room: room, isHost: me.isHost),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RoomCodeCard(
              code: room.code,
              mode: service.isOnline ? RoomMode.online : RoomMode.nearby,
              game: 'a Party Room',
              joinHint: joinHint,
              invite: partyInvite(code: room.code),
            ),
            if (me.isHost && !service.isOnline) ...[
              const SizedBox(height: AppSpacing.sm),
              _NearbyHint(address: service.hostAddress),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              '${room.players.length} of ${room.capacity} players',
              textAlign: TextAlign.center,
              style: AppText.label,
            ),
            const SizedBox(height: AppSpacing.xs),
            PlayerGrid(
              players: room.players,
              myId: myId,
              awayIds: room.awayIds,
              showReady: false,
            ),
          ],
        ),
      ),
    );
  }
}

/// For a nearby room: friends need the same Wi-Fi, and the address helps
/// if the code alone doesn't find it.
class _NearbyHint extends StatelessWidget {
  const _NearbyHint({required this.address});

  final String? address;

  @override
  Widget build(BuildContext context) {
    return InviteCard(
      address: address,
      text: 'Friends: join this Wi-Fi or hotspot first.',
    );
  }
}

class _LobbyAction extends ConsumerWidget {
  const _LobbyAction({required this.room, required this.isHost});

  final PartyRoom room;
  final bool isHost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final waiting = room.players.length < PartyRoom.minPlayers;
    final hint = waiting
        ? 'Waiting for friends to join...'
        : isHost
        ? PartyLobbyScreen.pickSoon
        : 'The host picks a game.';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(hint, textAlign: TextAlign.center, style: AppText.body),
        if (isHost) ...[
          const SizedBox(height: AppSpacing.sm),
          const GameButton(
            label: 'Pick a Game',
            icon: Icons.grid_view_rounded,
            onPressed: null,
          ),
        ],
      ],
    );
  }
}
