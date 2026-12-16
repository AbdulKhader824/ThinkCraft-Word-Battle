import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_dialog.dart';
import '../../core/widgets/game_screen.dart';
import '../../models/party_room.dart';
import '../../models/room.dart';
import '../../services/party/party_providers.dart';
import '../../services/rules/party_games.dart';
import '../../services/share_service.dart';
import '../../services/sound_service.dart';
import '../hub/game_catalog.dart';
import '../lobby/lobby_screen.dart';

/// The Party Room: the code, who is here, and the game the host picked,
/// with Ready for friends and Start for the host.
class PartyLobbyScreen extends ConsumerWidget {
  const PartyLobbyScreen({super.key});

  static const joinHint =
      'Friends open PlayPals, type this code under "Have a room code?" and '
      'tap Join.';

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
              // Ready only means something once there is a game to play.
              showReady: room.game != null,
            ),
            if (room.game case final game?) ...[
              const SizedBox(height: AppSpacing.md),
              PickedGameCard(
                game: game,
                settings: room.settings ?? PartyGames.defaults(game),
                onChange: me.isHost && !room.isPlaying
                    ? () => context.push(AppRoutes.partyPick)
                    : null,
              ),
            ],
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
    final service = ref.read(partyServiceProvider);
    final me = room.playerOrNull(service.localPlayerId);
    final here = [
      for (final player in room.players)
        if (!room.isAway(player.id)) player,
    ];
    final game = room.game;
    final needed = game == null
        ? PartyRoom.minPlayers
        : PartyGames.minPlayers(game);
    final notReady = [
      for (final player in here)
        if (!player.isHost && !player.isReady) player,
    ];

    final String hint;
    final Widget? button;
    if (game != null && room.isPlaying) {
      final name = GameCatalog.byId(game).name;
      hint = service.inGame
          ? 'Starting $name...'
          : '$name is on. You can play the next game!';
      button = null;
    } else if (here.length < PartyRoom.minPlayers) {
      hint = 'Waiting for friends to join...';
      button = isHost ? const _PickButton(onPressed: null) : null;
    } else if (isHost) {
      if (game == null) {
        hint = 'Pick a game to play together.';
        button = _PickButton(
          onPressed: () => context.push(AppRoutes.partyPick),
        );
      } else {
        hint = here.length < needed
            ? '${GameCatalog.byId(game).name} needs $needed players. Wait for '
                  'a friend, or pick another game.'
            : notReady.isEmpty
            ? 'Everyone is ready!'
            : notReady.length == 1
            ? 'Waiting for ${notReady.single.name} to get ready...'
            : 'Waiting for ${notReady.length} players to get ready...';
        button = GameButton(
          key: const ValueKey('party-start'),
          label: 'Start',
          icon: Icons.play_arrow_rounded,
          onPressed: PartyGames.canStart(room) ? service.startGame : null,
        );
      }
    } else if (game == null) {
      hint = room.picking
          ? '${room.host.name} is picking a game...'
          : '${room.host.name} picks a game.';
      button = null;
    } else {
      final ready = me?.isReady ?? false;
      final missing = needed - here.length;
      hint = missing > 0
          ? '${GameCatalog.byId(game).name} needs $needed players. Waiting '
                'for $missing more...'
          : ready
          ? 'Waiting for ${room.host.name} to start...'
          : 'Tap Ready when you are.';
      button = GameButton(
        key: const ValueKey('party-ready'),
        label: ready ? 'Not Ready' : "I'm Ready",
        icon: ready ? Icons.close_rounded : Icons.check_rounded,
        style: ready ? GameButtonStyle.sunshine : GameButtonStyle.mint,
        sound: GameSound.ready,
        onPressed: () => service.setReady(!ready),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (room.closesAt case final closesAt?) ClosingSoonNote(closesAt),
        Text(hint, textAlign: TextAlign.center, style: AppText.body),
        if (button != null) ...[const SizedBox(height: AppSpacing.sm), button],
      ],
    );
  }
}

/// An online room near the online server's 2-hour limit: how long is left,
/// so friends can make a new room before it closes. Shows nothing until
/// [warnFrom] is left.
class ClosingSoonNote extends StatefulWidget {
  const ClosingSoonNote(this.closesAt, {super.key});

  final DateTime closesAt;

  static const warnFrom = Duration(minutes: 15);

  /// The words for [left], or null while there's no need to warn yet.
  static String? words(Duration left) {
    if (left > warnFrom) return null;
    final minutes = (left.inSeconds / 60).ceil();
    if (minutes <= 1) {
      return 'This online room closes in a minute. Make a new room to keep '
          'playing.';
    }
    return 'This online room closes in $minutes minutes (they last 2 '
        'hours). Then make a new room to keep playing.';
  }

  @override
  State<ClosingSoonNote> createState() => _ClosingSoonNoteState();
}

class _ClosingSoonNoteState extends State<ClosingSoonNote> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = ClosingSoonNote.words(widget.closesAt.difference(clock.now()));
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Container(
        key: const ValueKey('party-closing-soon'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.sunshine,
          borderRadius: BorderRadius.circular(AppRadius.small),
          border: Border.all(color: AppColors.navy, width: 2),
        ),
        child: Row(
          children: [
            const Icon(Icons.schedule_rounded, color: AppColors.navy),
            const SizedBox(width: AppSpacing.xs),
            Expanded(child: Text(text, style: AppText.bodySmall)),
          ],
        ),
      ),
    );
  }
}

class _PickButton extends StatelessWidget {
  const _PickButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return GameButton(
      key: const ValueKey('party-pick'),
      label: 'Pick a Game',
      icon: Icons.grid_view_rounded,
      onPressed: onPressed,
    );
  }
}

/// The game the host picked: its picture, name and settings in a few
/// words. The host can tap Change to pick again.
class PickedGameCard extends StatelessWidget {
  const PickedGameCard({
    super.key,
    required this.game,
    required this.settings,
    this.onChange,
  });

  final String game;
  final Map<String, Object?> settings;
  final VoidCallback? onChange;

  static const _pictureWidth = 64.0;

  @override
  Widget build(BuildContext context) {
    final info = GameCatalog.byId(game);
    return GameCard(
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.small),
            child: Image.asset(
              info.picture,
              width: _pictureWidth,
              height: _pictureWidth * 4 / 3,
              fit: BoxFit.cover,
              cacheWidth:
                  (_pictureWidth * MediaQuery.devicePixelRatioOf(context))
                      .round(),
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Next game', style: AppText.bodySmall),
                Text(info.name, style: AppText.heading),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  PartyGames.describe(game, settings),
                  style: AppText.bodySmall,
                ),
              ],
            ),
          ),
          if (onChange != null)
            TextButton(
              key: const ValueKey('party-change'),
              onPressed: onChange,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.navy,
                minimumSize: const Size(0, AppSizes.minTapTarget),
              ),
              child: Text(
                'Change',
                style: AppText.label.copyWith(
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
