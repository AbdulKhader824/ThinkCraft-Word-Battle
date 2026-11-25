import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/countdown_ring.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/player_avatar.dart';
import '../../models/bomb_room.dart';
import '../../models/player.dart';
import '../../services/pass_the_bomb/bomb_providers.dart';
import '../../services/pass_the_bomb/bomb_service.dart';
import '../../services/sound_service.dart';
import '../gameplay/leave_game_guard.dart';

/// Pass the Bomb while it's lit, and the boom after.
class BombPlayScreen extends ConsumerWidget {
  const BombPlayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(bombRoomProvider);
    final service = ref.watch(bombServiceProvider);
    final myId = service.localPlayerId;
    ref.listen(bombRoomProvider, (previous, next) {
      _playSounds(ref, previous, next, service.localPlayerId);
    });
    if (room == null || myId == null) return const SizedBox.shrink();

    final body = switch (room.phase) {
      BombPhase.fuse => _FuseStage(
        key: ValueKey('fuse-${room.bombNumber}'),
        room: room,
        myId: myId,
        service: service,
      ),
      BombPhase.boom => _BoomStage(
        key: ValueKey('boom-${room.bombNumber}'),
        room: room,
        myId: myId,
      ),
      BombPhase.lobby || BombPhase.results => const SizedBox.shrink(),
    };

    return LeaveGameGuard(
      leave: service.leaveRoom,
      child: GameFrame(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TopBar(
                room: room,
                myId: myId,
                onLeave: () =>
                    confirmLeaveGame(context, ref, leave: service.leaveRoom),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }

  static void _playSounds(
    WidgetRef ref,
    BombRoom? previous,
    BombRoom? next,
    String? myId,
  ) {
    if (previous == null || next == null) return;
    if (next.phase == BombPhase.boom && previous.phase != BombPhase.boom) {
      playSound(ref, GameSound.boom);
      return;
    }
    if (next.phase != BombPhase.fuse) return;
    if (next.bombNumber != previous.bombNumber) {
      playSound(ref, GameSound.reveal);
      return;
    }
    if (next.holderId != previous.holderId) {
      // Passed on: a ding for solving it, a flick for everyone else.
      final solvedIt = previous.holderId == myId && next.passerId == myId;
      playSound(ref, solvedIt ? GameSound.valid : GameSound.swipe);
      return;
    }
    if (next.holderId == myId &&
        next.puzzleNumber != previous.puzzleNumber &&
        next.lockedUntil != null) {
      playSound(ref, GameSound.invalid);
    }
  }
}

/// Leave, which bomb this is, and this player's lives.
class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.room,
    required this.myId,
    required this.onLeave,
  });

  final BombRoom room;
  final String myId;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          elevation: 1,
          child: IconButton(
            tooltip: 'Leave game',
            iconSize: 26,
            constraints: const BoxConstraints(
              minWidth: AppSizes.minTapTarget,
              minHeight: AppSizes.minTapTarget,
            ),
            color: AppColors.navy,
            onPressed: onLeave,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bomb ${room.bombNumber}', style: AppText.label),
              Text(
                '${room.stillIn.length} of ${room.players.length} still in',
                style: AppText.bodySmall,
              ),
            ],
          ),
        ),
        Hearts(left: room.livesLeft(myId), total: room.settings.lives),
      ],
    );
  }
}

/// A row of hearts: full for lives left, broken for lives lost.
class Hearts extends StatelessWidget {
  const Hearts({
    super.key,
    required this.left,
    required this.total,
    this.size = 24,
  });

  final int left;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: left == 1 ? '1 life left' : '$left lives left',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Icon(
              i < left ? Icons.favorite_rounded : Icons.heart_broken_rounded,
              color: i < left ? AppColors.invalid : AppColors.outline,
              size: size,
            ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ fuse

class _FuseStage extends StatefulWidget {
  const _FuseStage({
    super.key,
    required this.room,
    required this.myId,
    required this.service,
  });

  final BombRoom room;
  final String myId;
  final BombService service;

  @override
  State<_FuseStage> createState() => _FuseStageState();
}

class _FuseStageState extends State<_FuseStage> {
  Timer? _tick;
  bool _ticksFast = false;

  @override
  void initState() {
    super.initState();
    _startTicking();
  }

  @override
  void didUpdateWidget(_FuseStage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.room.hurry != _ticksFast) _startTicking();
  }

  /// The bomb ticks for everyone; faster near the end.
  void _startTicking() {
    _tick?.cancel();
    _ticksFast = widget.room.hurry;
    _tick = Timer.periodic(
      Duration(milliseconds: _ticksFast ? 350 : 1000),
      (_) => playSoundFrom(context, GameSound.tick),
    );
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final holder = room.playerOrNull(room.holderId);
    if (holder == null) return const SizedBox.shrink();
    final mine = holder.id == widget.myId;
    final puzzle = room.puzzle;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: _Bomb(hurry: room.hurry, size: mine ? 72 : 110),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          mine ? 'You have the bomb!' : '${holder.name} has the bomb!',
          key: const ValueKey('holder'),
          textAlign: TextAlign.center,
          style: AppText.title,
        ),
        Text(
          _passNote(room, holder),
          textAlign: TextAlign.center,
          style: AppText.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: mine && puzzle != null
              ? _PuzzleCard(
                  key: ValueKey('puzzle-${room.puzzleNumber}'),
                  room: room,
                  puzzle: puzzle,
                  onAnswer: (choice) =>
                      widget.service.answer(room.puzzleNumber, choice),
                )
              : _Table(room: room, myId: widget.myId),
        ),
      ],
    );
  }

  String _passNote(BombRoom room, Player holder) {
    final passer = room.playerOrNull(room.passerId);
    final mine = holder.id == widget.myId;
    if (passer == null) {
      return mine ? 'Solve it to pass it on, quick!' : 'Hope it skips you...';
    }
    final from = passer.id == widget.myId ? 'You' : passer.name;
    final to = mine ? 'you' : holder.name;
    return '$from passed it to $to!';
  }
}

/// The bomb, wobbling, and shaking harder when the fuse is nearly gone.
class _Bomb extends StatefulWidget {
  const _Bomb({required this.hurry, required this.size});

  final bool hurry;
  final double size;

  @override
  State<_Bomb> createState() => _BombState();
}

class _BombState extends State<_Bomb> with SingleTickerProviderStateMixin {
  late final _wobble = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(_Bomb oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update();
  }

  void _update() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _wobble.stop();
      return;
    }
    _wobble.duration = Duration(milliseconds: widget.hurry ? 160 : 500);
    if (!_wobble.isAnimating) _wobble.repeat(reverse: true);
  }

  @override
  void dispose() {
    _wobble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bomb = Semantics(
      label: widget.hurry ? 'The bomb, about to go off' : 'The bomb',
      child: Text('💣', style: TextStyle(fontSize: widget.size, height: 1.1)),
    );
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _wobble,
        builder: (context, child) => Transform.rotate(
          angle: (widget.hurry ? 0.22 : 0.1) * (_wobble.value * 2 - 1),
          child: child,
        ),
        child: bomb,
      ),
    );
  }
}

/// The holder's puzzle and its four answers. After a wrong answer the
/// answers are locked for a moment.
class _PuzzleCard extends StatefulWidget {
  const _PuzzleCard({
    super.key,
    required this.room,
    required this.puzzle,
    required this.onAnswer,
  });

  final BombRoom room;
  final BombPuzzle puzzle;
  final ValueChanged<int> onAnswer;

  @override
  State<_PuzzleCard> createState() => _PuzzleCardState();
}

class _PuzzleCardState extends State<_PuzzleCard> {
  bool _sent = false;
  Timer? _unlock;

  bool get _locked {
    final until = widget.room.lockedUntil;
    return until != null && clock.now().isBefore(until);
  }

  @override
  void initState() {
    super.initState();
    final until = widget.room.lockedUntil;
    if (until != null) {
      final wait = until.difference(clock.now());
      if (wait > Duration.zero) {
        _unlock = Timer(wait, () {
          if (mounted) setState(() {});
        });
      }
    }
  }

  @override
  void dispose() {
    _unlock?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locked = _locked;
    final puzzle = widget.puzzle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: GameCard(
            color: locked ? AppColors.coral : AppColors.sunshine,
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (locked)
                      Text(
                        'Oops! Try this one...',
                        key: const ValueKey('locked'),
                        style: AppText.label,
                      ),
                    Text(
                      puzzle.prompt,
                      key: const ValueKey('puzzle-prompt'),
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final row in [
          [0, 1],
          [2, 3],
        ]) ...[
          Row(
            children: [
              for (final (i, option) in row.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: _AnswerTile(
                    key: ValueKey('option-$option'),
                    label: puzzle.options[option],
                    onTap: locked || _sent
                        ? null
                        : () {
                            setState(() => _sent = true);
                            widget.onAnswer(option);
                          },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
        ],
      ],
    );
  }
}

class _AnswerTile extends StatelessWidget {
  const _AnswerTile({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: Opacity(
        opacity: onTap == null ? 0.6 : 1,
        child: Material(
          color: AppColors.cream,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap == null
                ? null
                : () {
                    playSoundFrom(context, GameSound.tap);
                    onTap!();
                  },
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: AppColors.navy, width: 2),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppText.heading,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Everyone's faces and lives, with the bomb by whoever holds it.
class _Table extends StatelessWidget {
  const _Table({required this.room, required this.myId});

  final BombRoom room;
  final String myId;

  @override
  Widget build(BuildContext context) {
    final iAmOut = room.isOut(myId);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (iAmOut) ...[
            GameCard(
              color: AppColors.lavender,
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Text(
                "You're out. Cheer them on!",
                textAlign: TextAlign.center,
                style: AppText.heading,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final player in room.players)
                _Seat(
                  key: ValueKey('seat-${player.id}'),
                  room: room,
                  player: player,
                  isMe: player.id == myId,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Seat extends StatelessWidget {
  const _Seat({
    super.key,
    required this.room,
    required this.player,
    required this.isMe,
  });

  final BombRoom room;
  final Player player;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final holding = room.holderId == player.id;
    final out = room.isOut(player.id);
    final away = room.awayIds.contains(player.id);
    final radius = BorderRadius.circular(AppRadius.small);
    final name = isMe ? 'You' : player.name;
    return Semantics(
      label:
          '$name${holding ? ', has the bomb' : ''}'
          '${out ? ', out' : ''}${away ? ', away' : ''}',
      excludeSemantics: true,
      child: Opacity(
        opacity: out || away ? 0.45 : 1,
        child: Container(
          width: 100,
          padding: const EdgeInsets.all(AppSpacing.xs),
          decoration: BoxDecoration(
            color: holding ? AppColors.peach : AppColors.cream,
            borderRadius: radius,
            border: Border.all(
              color: holding ? AppColors.navy : AppColors.outline,
              width: holding ? 3 : 2,
            ),
          ),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  PlayerAvatar(index: player.avatarIndex, size: 56),
                  if (holding)
                    const Positioned(
                      right: -10,
                      bottom: -6,
                      child: Text('💣', style: TextStyle(fontSize: 26)),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.label,
              ),
              if (out)
                Text('Out', style: AppText.bodySmall)
              else
                Hearts(
                  left: room.livesLeft(player.id),
                  total: room.settings.lives,
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ boom

class _BoomStage extends StatelessWidget {
  const _BoomStage({super.key, required this.room, required this.myId});

  final BombRoom room;
  final String myId;

  @override
  Widget build(BuildContext context) {
    final popped = room.playerOrNull(room.poppedId);
    final deadline = room.deadline;
    if (popped == null) return const SizedBox.shrink();
    final me = popped.id == myId;
    final out = room.isOut(popped.id);
    final left = room.livesLeft(popped.id);
    final over = room.stillIn.length < BombRoom.minPlayers;
    final String fate;
    if (out) {
      fate = me ? "You're out!" : '${popped.name} is out!';
    } else {
      fate = left == 1 ? '1 life left' : '$left lives left';
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.md),
          const Center(child: Text('💥', style: TextStyle(fontSize: 110))),
          Text(
            'BOOM!',
            key: const ValueKey('boom'),
            textAlign: TextAlign.center,
            style: AppText.display,
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(child: PlayerAvatar(index: popped.avatarIndex, size: 80)),
          const SizedBox(height: AppSpacing.xs),
          Text(
            me ? 'It went off on you!' : 'It went off on ${popped.name}!',
            key: const ValueKey('popped'),
            textAlign: TextAlign.center,
            style: AppText.title,
          ),
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: Hearts(left: left, total: room.settings.lives, size: 32),
          ),
          Text(fate, textAlign: TextAlign.center, style: AppText.heading),
          const SizedBox(height: AppSpacing.lg),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (deadline != null) ...[
                CountdownRing(
                  deadline: deadline,
                  total: BombRoom.boomTime,
                  size: 48,
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              Text(
                over ? 'And the winner is...' : 'Next bomb coming...',
                style: AppText.label,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
