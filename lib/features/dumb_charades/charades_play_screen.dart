import 'dart:async';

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
import '../../core/widgets/player_avatar.dart';
import '../../models/charades_game.dart';
import '../../services/charades_movies.dart';
import '../../services/charades_providers.dart';
import '../../services/sound_service.dart';
import 'charades_setup_screen.dart';

/// Asks before ending the game early, then shows the results.
Future<void> confirmEndCharades(BuildContext context, WidgetRef ref) async {
  final confirmed = await showGameConfirm(
    context,
    title: 'End the game?',
    message: 'The game ends now and the scores so far are shown.',
    confirmLabel: 'End Game',
    cancelLabel: 'Keep Playing',
  );
  if (confirmed) ref.read(charadesProvider.notifier).finish();
}

/// A turn of Dumb Charades: the phone goes to the actor, they see their
/// movie, act it out against the clock, then the points.
class CharadesPlayScreen extends ConsumerWidget {
  const CharadesPlayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final game = ref.watch(charadesProvider);
    ref.listen(charadesProvider, (previous, next) {
      if (next == null || previous == null) return;
      if (next.phase == CharadesPhase.finished &&
          previous.phase != CharadesPhase.finished) {
        context.pushReplacement(AppRoutes.charadesResults);
        return;
      }
      if (next.phase == CharadesPhase.turnOver &&
          previous.phase == CharadesPhase.acting) {
        playSound(
          ref,
          next.lastPoints > 0 ? GameSound.valid : GameSound.invalid,
        );
      } else if (next.phase == CharadesPhase.acting &&
          next.secondsLeft < previous.secondsLeft &&
          next.secondsLeft <= CharadesGame.hurrySeconds) {
        playSound(ref, GameSound.tick);
      }
    });
    if (game == null || game.phase == CharadesPhase.finished) {
      return const SizedBox.shrink();
    }
    final notifier = ref.read(charadesProvider.notifier);

    final stage = switch (game.phase) {
      CharadesPhase.handOver => _HandOverStage(
        key: ValueKey('hand-${game.round}-${game.secondTurn}'),
        game: game,
        onReady: notifier.reveal,
      ),
      CharadesPhase.peek => _PeekStage(
        game: game,
        onSwap: notifier.swap,
        onStart: notifier.startActing,
      ),
      CharadesPhase.acting => _ActingStage(
        game: game,
        onTick: notifier.tick,
        onGotIt: notifier.gotIt,
        onGiveUp: notifier.giveUp,
      ),
      _ => _TurnOverStage(game: game, onNext: notifier.next),
    };

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) confirmEndCharades(context, ref);
      },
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
                game: game,
                onEnd: () => confirmEndCharades(context, ref),
              ),
              const SizedBox(height: AppSpacing.xs),
              _Scores(game: game),
              const SizedBox(height: AppSpacing.sm),
              Expanded(child: stage),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.game, required this.onEnd});

  final CharadesGame game;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          elevation: 1,
          child: IconButton(
            tooltip: 'End game',
            iconSize: 26,
            constraints: const BoxConstraints(
              minWidth: AppSizes.minTapTarget,
              minHeight: AppSizes.minTapTarget,
            ),
            color: AppColors.navy,
            onPressed: onEnd,
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            'Round ${game.round} of ${game.settings.rounds}',
            style: AppText.label,
          ),
        ),
      ],
    );
  }
}

/// Both teams' points, with the team whose turn it is highlighted.
class _Scores extends StatelessWidget {
  const _Scores({required this.game});

  final CharadesGame game;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (final team in CharadesTeam.values) ...[
          if (team != CharadesTeam.values.first)
            const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Semantics(
              label: '${team.label}: ${game.scoreOf(team)} points',
              excludeSemantics: true,
              child: Container(
                key: ValueKey('score-${team.name}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: team == game.team ? teamColour(team) : AppColors.cream,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                  border: Border.all(
                    color: team == game.team
                        ? AppColors.navy
                        : AppColors.outline,
                    width: team == game.team ? 3 : 2,
                  ),
                ),
                child: Row(
                  children: [
                    Text(team.emoji, style: AppText.heading),
                    const SizedBox(width: AppSpacing.xxs),
                    Expanded(
                      child: Text(
                        team.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.bodySmall,
                      ),
                    ),
                    Text('${game.scoreOf(team)}', style: AppText.heading),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ------------------------------------------------------------- hand over

class _HandOverStage extends StatelessWidget {
  const _HandOverStage({super.key, required this.game, required this.onReady});

  final CharadesGame game;
  final VoidCallback onReady;

  @override
  Widget build(BuildContext context) {
    final actor = game.actingPlayer;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Text(
                    "${game.team.emoji} ${game.team.label}'s turn",
                    textAlign: TextAlign.center,
                    style: AppText.heading,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PlayerAvatar(index: actor.avatarIndex, size: 120),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Pass the phone to ${actor.name}',
                    key: const ValueKey('actor-name'),
                    textAlign: TextAlign.center,
                    style: AppText.title,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Only ${actor.name} looks at the screen! '
                    '${game.team.label}, get ready to guess.',
                    textAlign: TextAlign.center,
                    style: AppText.body,
                  ),
                ],
              ),
            ),
          ),
        ),
        GameButton(
          label: "I'm ${actor.name}: show me",
          icon: Icons.visibility_rounded,
          sound: GameSound.reveal,
          onPressed: onReady,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------ peek

/// The movie and how many words it has.
class _MovieCard extends StatelessWidget {
  const _MovieCard({required this.movie});

  final String movie;

  @override
  Widget build(BuildContext context) {
    final words = CharadesMovies.wordCount(movie);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('🎬 Your movie', style: AppText.label),
        const SizedBox(height: AppSpacing.xs),
        Text(
          movie,
          key: const ValueKey('movie'),
          textAlign: TextAlign.center,
          style: AppText.title,
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          words == 1 ? '1 word' : '$words words',
          key: const ValueKey('word-count'),
          style: AppText.body,
        ),
      ],
    );
  }
}

class _PeekStage extends StatelessWidget {
  const _PeekStage({
    required this.game,
    required this.onSwap,
    required this.onStart,
  });

  final CharadesGame game;
  final VoidCallback onSwap;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final swaps = game.swapsLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: GameCard(
            color: teamColour(game.team),
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _MovieCard(movie: game.movie ?? ''),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'No talking! Show the number of words with your '
                      'fingers, then act it out.',
                      textAlign: TextAlign.center,
                      style: AppText.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        GameButton(
          label: 'Start acting!',
          icon: Icons.play_arrow_rounded,
          sound: GameSound.ready,
          onPressed: onStart,
        ),
        const SizedBox(height: AppSpacing.xs),
        GameButton(
          key: const ValueKey('swap'),
          label: swaps > 0
              ? "Don't know it? Swap ($swaps left)"
              : 'No swaps left',
          icon: Icons.swap_horiz_rounded,
          style: GameButtonStyle.lavender,
          compact: true,
          onPressed: swaps > 0 ? onSwap : null,
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- acting

/// The clock runs. The movie stays hidden, so the team can't peek, until
/// the actor holds the card.
class _ActingStage extends StatefulWidget {
  const _ActingStage({
    required this.game,
    required this.onTick,
    required this.onGotIt,
    required this.onGiveUp,
  });

  final CharadesGame game;
  final VoidCallback onTick;
  final VoidCallback onGotIt;
  final VoidCallback onGiveUp;

  @override
  State<_ActingStage> createState() => _ActingStageState();
}

class _ActingStageState extends State<_ActingStage> {
  late final Timer _timer;
  bool _peeking = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => widget.onTick());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final total = game.settings.turnSeconds;
    final left = game.secondsLeft;
    final hurry = left <= CharadesGame.hurrySeconds;
    final ringColour = left * 9 <= total
        ? AppColors.invalid
        : left * 3 <= total
        ? AppColors.sunshineDeep
        : AppColors.mintDeep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${game.actingPlayer.name} is acting',
          textAlign: TextAlign.center,
          style: AppText.heading,
        ),
        const SizedBox(height: AppSpacing.sm),
        Center(
          child: Semantics(
            label: '$left seconds left',
            excludeSemantics: true,
            child: SizedBox(
              width: 150,
              height: 150,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: left / total,
                    strokeWidth: 12,
                    color: ringColour,
                    backgroundColor: AppColors.outline,
                  ),
                  Center(
                    child: Text(
                      '$left',
                      key: const ValueKey('seconds-left'),
                      style: AppText.display.copyWith(
                        color: hurry ? AppColors.invalid : AppColors.navy,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Expanded(
          child: Semantics(
            button: true,
            label: _peeking ? null : 'Hold to see the movie',
            child: GestureDetector(
              key: const ValueKey('hold-to-see'),
              onTapDown: (_) => setState(() => _peeking = true),
              onTapUp: (_) => setState(() => _peeking = false),
              onTapCancel: () => setState(() => _peeking = false),
              child: GameCard(
                color: _peeking ? teamColour(game.team) : AppColors.cream,
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Center(
                  child: SingleChildScrollView(
                    child: _peeking
                        ? _MovieCard(movie: game.movie ?? '')
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.touch_app_rounded,
                                color: AppColors.navy,
                                size: 40,
                              ),
                              Text(
                                'Forgot it? Hold here to see the movie',
                                textAlign: TextAlign.center,
                                style: AppText.body,
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        GameButton(
          label: 'Got it!',
          icon: Icons.check_circle_rounded,
          onPressed: widget.onGotIt,
        ),
        const SizedBox(height: AppSpacing.xs),
        GameButton(
          label: 'Give up',
          icon: Icons.flag_rounded,
          style: GameButtonStyle.lavender,
          compact: true,
          onPressed: widget.onGiveUp,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- turn over

class _TurnOverStage extends StatelessWidget {
  const _TurnOverStage({required this.game, required this.onNext});

  final CharadesGame game;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final points = game.lastPoints;
    final guessed = points > 0;
    final used = game.settings.turnSeconds - game.secondsLeft;
    final String headline;
    final String detail;
    if (guessed) {
      headline = 'Got it in ${used}s!';
      detail = '+$points for ${game.team.label}';
    } else if (game.secondsLeft == 0) {
      headline = "Time's up!";
      detail = 'No points this time.';
    } else {
      headline = 'Given up';
      detail = 'No points this time.';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: GameCard(
            color: guessed ? AppColors.mint : AppColors.cream,
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    Text(guessed ? '🎉' : '⏰', style: AppText.display),
                    Text(
                      headline,
                      key: const ValueKey('turn-headline'),
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      detail,
                      textAlign: TextAlign.center,
                      style: AppText.body,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text('The movie was', style: AppText.label),
                    Text(
                      game.movie ?? '',
                      key: const ValueKey('answer'),
                      textAlign: TextAlign.center,
                      style: AppText.heading,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        GameButton(
          label: game.isLastTurn
              ? 'See results'
              : 'Next: ${game.team.other.label}',
          icon: game.isLastTurn
              ? Icons.emoji_events_rounded
              : Icons.arrow_forward_rounded,
          onPressed: onNext,
        ),
      ],
    );
  }
}
