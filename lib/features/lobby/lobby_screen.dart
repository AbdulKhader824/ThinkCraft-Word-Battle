import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/player_avatar.dart';
import '../../models/game_settings.dart';
import '../../models/player.dart';
import '../../models/room.dart';
import '../../services/app_game_service.dart';
import '../../services/game_providers.dart';
import '../../services/share_service.dart';
import '../../services/sound_service.dart';
import '../gameplay/category_picture.dart';
import '../gameplay/leave_game_guard.dart';
import 'ready_badge.dart';
import 'room_form_widgets.dart';

class LobbyScreen extends ConsumerWidget {
  const LobbyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(gameRoomProvider);
    final myId = ref.watch(gameServiceProvider).localPlayerId;
    ref.listen(gameRoomProvider, (previous, next) {
      int readyOthers(Room? room) => (room?.players ?? const [])
          .where((player) => player.id != myId && player.isReady)
          .length;
      if (readyOthers(next) > readyOthers(previous)) {
        playSound(ref, GameSound.ready);
      }
    });
    if (room == null || myId == null) return const SizedBox.shrink();

    return LeaveGameGuard(
      child: GameScreen(
        title: 'Game Lobby',
        onBack: () => confirmLeaveGame(context, ref),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RoomCodeCard(code: room.code, mode: room.mode, game: 'Word Battle'),
            if (room.mode == RoomMode.nearby &&
                room.playerById(myId).isHost) ...[
              const SizedBox(height: AppSpacing.sm),
              InviteCard(address: _hostAddress(ref)),
            ],
            const SizedBox(height: AppSpacing.sm),
            _SettingsSummary(
              settings: room.settings,
              hasBots:
                  room.mode == RoomMode.practice ||
                  room.fillWithBots ||
                  room.players.any((player) => player.isBot),
            ),
            const SizedBox(height: AppSpacing.md),
            if (room.mode != RoomMode.practice) ...[
              _SeatsLine(room: room),
              const SizedBox(height: AppSpacing.xs),
            ],
            PlayerGrid(players: room.players, myId: myId),
            const SizedBox(height: AppSpacing.lg),
            _LobbyAction(room: room, me: room.playerById(myId)),
          ],
        ),
      ),
    );
  }
}

/// Where friends can reach this phone's nearby room, if it's hosting one.
String? _hostAddress(WidgetRef ref) {
  final service = ref.read(gameServiceProvider);
  return service is AppGameService ? service.hostAddress : null;
}

/// Tells friends how to join this phone's nearby room.
class InviteCard extends StatelessWidget {
  const InviteCard({
    super.key,
    required this.address,
    this.text = 'Friends: join this Wi-Fi or hotspot, then tap Join Room.',
  });

  final String? address;

  /// How friends get in.
  final String text;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      color: AppColors.sky,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          const Icon(Icons.wifi_rounded, color: AppColors.navy, size: 32),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: AppText.bodySmall),
                if (address != null)
                  Text(
                    "Can't find it? Host address: $address",
                    style: AppText.bodySmall,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The room's code, big. In an online room it has a Share button, since
/// friends anywhere join by typing the code.
class RoomCodeCard extends ConsumerWidget {
  const RoomCodeCard({
    super.key,
    required this.code,
    required this.mode,
    required this.game,
    this.joinHint,
    this.invite,
  });

  final String code;
  final RoomMode mode;

  /// The game's name, for the message friends are sent.
  final String game;

  /// How friends join, in place of the online room's words. With [invite],
  /// the card shows them and Share code in a nearby room too.
  final String? joinHint;

  /// The message Share code sends, in place of the game's online invite.
  final String? invite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onNavy = AppText.bodySmall.copyWith(color: Colors.white);

    return GameCard(
      color: AppColors.navy,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          Text('Room code', style: onNavy),
          Text(
            code,
            style: AppText.title.copyWith(
              color: AppColors.sunshine,
              letterSpacing: 4,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          RoomModeChip(mode: mode),
          if (mode == RoomMode.online || invite != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              joinHint ??
                  'Send friends the code. They tap Join Room, pick Friends '
                      'online and type it.',
              textAlign: TextAlign.center,
              style: onNavy,
            ),
            const SizedBox(height: AppSpacing.sm),
            GameButton(
              label: 'Share code',
              icon: Icons.share_rounded,
              style: GameButtonStyle.sunshine,
              onPressed: () => ref.read(shareTextProvider)(
                invite ?? onlineInvite(game: game, code: code),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Shows everyone the host's choices before the game starts.
class _SettingsSummary extends StatelessWidget {
  const _SettingsSummary({required this.settings, required this.hasBots});

  final GameSettings settings;

  /// Whether to say how well the bots play.
  final bool hasBots;

  @override
  Widget build(BuildContext context) {
    final rounds = settings.rounds == 1
        ? '1 round'
        : '${settings.rounds} rounds';
    final categories = settings.usesEveryCategory
        ? 'All categories'
        : '${settings.categories.length} categories';

    return GameCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$rounds · ${settings.answerSeconds}s each · $categories',
            style: AppText.label,
          ),
          Text(
            [
              'Answers: ${settings.answerCheck.label}',
              if (hasBots) 'Bots: ${settings.botLevel.label}',
            ].join(' · '),
            style: AppText.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final category in settings.categories)
                CategoryPicture(
                  category: category,
                  height: 36,
                  semanticLabel: category.label,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How full a nearby room is, and what happens to the empty seats.
class _SeatsLine extends StatelessWidget {
  const _SeatsLine({required this.room});

  final Room room;

  @override
  Widget build(BuildContext context) {
    final empty = room.emptySeats;
    final seats = '${room.players.length} of ${room.capacity} players';
    final note = empty == 0
        ? 'Room full'
        : room.fillWithBots
        ? (empty == 1 ? '1 bot joins at start' : '$empty bots join at start')
        : 'No bots';

    return Text(
      '$seats · $note',
      textAlign: TextAlign.center,
      style: AppText.label,
    );
  }
}

class PlayerGrid extends StatelessWidget {
  const PlayerGrid({
    super.key,
    required this.players,
    required this.myId,
    this.awayIds = const {},
    this.showReady = true,
  });

  static const _colors = [
    AppColors.mint,
    AppColors.sky,
    AppColors.sunshine,
    AppColors.coral,
    AppColors.lavender,
    AppColors.peach,
  ];

  final List<Player> players;
  final String myId;

  /// Players whose phone lost its connection, shown greyed out as Away.
  final Set<String> awayIds;

  /// False where nobody gets ready, so the badge would only confuse.
  final bool showReady;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - AppSpacing.xs) / 2;

        return Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: [
            // Each player pops in when they arrive. The key keeps a card's
            // animation with its player, so only newcomers pop.
            for (final (index, player) in players.indexed)
              Entrance(
                key: ValueKey(player.id),
                index: index,
                fromScale: 0.7,
                child: SizedBox(
                  width: width,
                  child: _PlayerCard(
                    player: player,
                    isMe: player.id == myId,
                    color: awayIds.contains(player.id)
                        ? AppColors.disabled
                        : _colors[index % _colors.length],
                    away: awayIds.contains(player.id),
                    showReady: showReady,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.player,
    required this.isMe,
    required this.color,
    this.away = false,
    this.showReady = true,
  });

  final Player player;
  final bool isMe;
  final Color color;
  final bool away;
  final bool showReady;

  String get _role {
    if (player.isHost) return isMe ? 'Host (you)' : 'Host';
    if (away) return 'Away';
    return isMe ? 'You' : 'Player';
  }

  @override
  Widget build(BuildContext context) {
    return GameCard(
      color: color,
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Row(
        children: [
          // The host wears a crown.
          Stack(
            clipBehavior: Clip.none,
            children: [
              PlayerAvatar(index: player.avatarIndex, size: 52),
              if (player.isHost)
                Positioned(
                  top: -14,
                  left: 10,
                  child: SvgPicture.asset(
                    AppAssets.crown,
                    width: 32,
                    semanticsLabel: 'Host',
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label,
                ),
                Row(
                  children: [
                    if (player.isHost) ...[
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: AppColors.navy,
                        size: 18,
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                    ],
                    Flexible(
                      child: Text(
                        _role,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodySmall,
                      ),
                    ),
                  ],
                ),
                if (showReady) ReadyBadge(isReady: player.isReady),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LobbyAction extends ConsumerWidget {
  const _LobbyAction({required this.room, required this.me});

  final Room room;
  final Player me;

  String get _hint {
    if (!me.isHost) return 'The host starts when everyone is ready.';
    if (room.players.length < 2 && !room.fillWithBots) {
      return 'Waiting for friends to join...';
    }

    final waiting = room.players.where((player) => !player.isReady).length;
    if (waiting == 0 && room.mode != RoomMode.practice && room.fillWithBots) {
      return room.players.length < 2
          ? 'Start now to play with bots, or wait for friends.'
          : 'Everyone is ready! Bots fill the empty seats.';
    }
    if (waiting == 0) return 'Everyone is ready!';
    return waiting == 1
        ? 'Waiting for 1 player to get ready.'
        : 'Waiting for $waiting players to get ready.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.read(gameServiceProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_hint, textAlign: TextAlign.center, style: AppText.body),
        const SizedBox(height: AppSpacing.sm),
        if (me.isHost)
          GameButton(
            label: 'Start Game',
            icon: Icons.play_arrow_rounded,
            onPressed: room.canStart ? service.startRound : null,
          )
        else
          GameButton(
            label: me.isReady ? 'Not Ready' : "I'm Ready",
            icon: me.isReady ? Icons.close_rounded : Icons.check_circle_rounded,
            style: me.isReady ? GameButtonStyle.coral : GameButtonStyle.mint,
            onPressed: () => service.setReady(!me.isReady),
          ),
      ],
    );
  }
}
