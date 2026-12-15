import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/confetti_burst.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/player_avatar.dart';
import '../../models/bomb_room.dart';
import '../../models/player.dart';
import '../../services/pass_the_bomb/bomb_providers.dart';
import '../../services/rules/bomb_rules.dart';
import '../../services/sound_service.dart';
import '../party/back_to_room.dart';
import '../gameplay/leave_game_guard.dart';
import 'bomb_play_screen.dart';

/// The last one standing, everyone's places, and the quickest thinker.
class BombResultsScreen extends ConsumerStatefulWidget {
  const BombResultsScreen({super.key});

  @override
  ConsumerState<BombResultsScreen> createState() => _BombResultsScreenState();
}

class _BombResultsScreenState extends ConsumerState<BombResultsScreen> {
  bool _playedFanfare = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_playedFanfare) return;
    _playedFanfare = true;
    final room = ref.read(bombRoomProvider);
    final myId = ref.read(bombServiceProvider).localPlayerId;
    final won = room != null && _won(room, myId);
    playSound(ref, won ? GameSound.win : GameSound.results);
  }

  static bool _won(BombRoom room, String? myId) =>
      BombRules.places(room)
          .any((entry) => entry.playerId == myId && entry.place == 1);

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(bombRoomProvider);
    final service = ref.watch(bombServiceProvider);
    final myId = service.localPlayerId;
    if (room == null || myId == null) return const SizedBox.shrink();

    final places = BombRules.places(room);
    final isHost = room.host.id == myId;
    final inParty = playingInParty(ref);

    return LeaveGameGuard(
      leave: service.leaveRoom,
      child: GameFrame(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      Entrance(
                        child: _WinnerBanner(
                          room: room,
                          places: places,
                          myId: myId,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text('Places', style: AppText.heading),
                      const SizedBox(height: AppSpacing.xs),
                      for (final (index, entry) in places.indexed) ...[
                        Entrance(
                          index: index + 1,
                          child: _PlayerLine(
                            room: room,
                            player: room.playerOrNull(entry.playerId)!,
                            place: entry.place,
                            isMe: entry.playerId == myId,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                      ],
                      const SizedBox(height: AppSpacing.xs),
                      Entrance(
                        index: places.length + 1,
                        child: _Quickest(room: room, myId: myId),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.xs,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (inParty)
                        const BackToRoomButton()
                      else ...[
                        GameButton(
                          label: isHost
                              ? 'New Game'
                              : 'Host can start a New Game',
                          icon: Icons.replay_rounded,
                          compact: true,
                          onPressed: isHost ? service.newGame : null,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        GameButton(
                          label: 'Return Home',
                          icon: Icons.home_rounded,
                          style: GameButtonStyle.sky,
                          compact: true,
                          onPressed: service.leaveRoom,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            if (_won(room, myId))
              const Positioned.fill(
                child: IgnorePointer(child: ConfettiBurst()),
              ),
          ],
        ),
      ),
    );
  }
}

class _WinnerBanner extends StatelessWidget {
  const _WinnerBanner({
    required this.room,
    required this.places,
    required this.myId,
  });

  final BombRoom room;
  final List<({String playerId, int place})> places;
  final String myId;

  @override
  Widget build(BuildContext context) {
    final winners = [
      for (final entry in places)
        if (entry.place == 1) entry.playerId,
    ];
    final String headline;
    if (winners.length == 1) {
      headline = winners.single == myId
          ? 'You win!'
          : '${room.playerOrNull(winners.single)!.name} wins!';
    } else {
      headline = "It's a tie!";
    }

    return GameCard(
      color: AppColors.navy,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: AppColors.sunshine,
            size: 56,
          ),
          Text(
            headline,
            key: const ValueKey('winner'),
            textAlign: TextAlign.center,
            style: AppText.title.copyWith(color: Colors.white),
          ),
          Text(
            winners.length == 1
                ? 'The last one standing after ${room.bombNumber} '
                      '${room.bombNumber == 1 ? 'bomb' : 'bombs'}'
                : 'Still standing when the game ended',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _PlayerLine extends StatelessWidget {
  const _PlayerLine({
    required this.room,
    required this.player,
    required this.place,
    required this.isMe,
  });

  final BombRoom room;
  final Player player;
  final int place;
  final bool isMe;

  Color? get _trophy => switch (place) {
    1 => AppColors.gold,
    2 => AppColors.silver,
    3 => AppColors.bronze,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final trophy = _trophy;
    final passes = room.passesOf(player.id);
    final out = room.isOut(player.id);
    return GameCard(
      color: isMe ? AppColors.backgroundMint : AppColors.cream,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                if (trophy != null)
                  Icon(Icons.emoji_events_rounded, color: trophy, size: 24),
                Text('#$place', style: AppText.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          PlayerAvatar(index: player.avatarIndex, size: 48),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMe ? '${player.name} (you)' : player.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.label,
                ),
                Text(
                  passes == 1 ? '1 pass' : '$passes passes',
                  style: AppText.bodySmall,
                ),
              ],
            ),
          ),
          if (out)
            Text('Out', style: AppText.label)
          else
            Hearts(
              left: room.livesLeft(player.id),
              total: room.settings.lives,
              size: 20,
            ),
        ],
      ),
    );
  }
}

/// Whoever solved the most puzzles.
class _Quickest extends StatelessWidget {
  const _Quickest({required this.room, required this.myId});

  final BombRoom room;
  final String myId;

  @override
  Widget build(BuildContext context) {
    final quickest = BombRules.quickest(room);
    final names = [
      for (final id in quickest)
        id == myId ? 'You' : room.playerOrNull(id)!.name,
    ];
    final most = quickest.isEmpty ? 0 : room.passesOf(quickest.first);
    return GameCard(
      color: AppColors.sunshine,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('⚡ Quickest thinker', style: AppText.heading),
          Text(
            names.isEmpty
                ? 'Nobody passed the bomb this time!'
                : '${names.join(' and ')}: $most '
                      '${most == 1 ? 'puzzle' : 'puzzles'} solved',
            key: const ValueKey('quickest'),
            style: AppText.body,
          ),
        ],
      ),
    );
  }
}
