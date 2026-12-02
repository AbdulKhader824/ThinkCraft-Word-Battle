import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/confetti_burst.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/player_avatar.dart';
import '../../models/charades_game.dart';
import '../../services/charades_providers.dart';
import '../../services/rules/charades_rules.dart';
import '../../services/sound_service.dart';
import 'charades_setup_screen.dart';

/// The winning team, the Best Actor and each team's players, with Play
/// Again.
class CharadesResultsScreen extends ConsumerStatefulWidget {
  const CharadesResultsScreen({super.key});

  @override
  ConsumerState<CharadesResultsScreen> createState() =>
      _CharadesResultsScreenState();
}

class _CharadesResultsScreenState extends ConsumerState<CharadesResultsScreen> {
  bool _playedFanfare = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_playedFanfare) return;
    _playedFanfare = true;
    final game = ref.read(charadesProvider);
    final someoneWon = game != null && CharadesRules.winners(game).isNotEmpty;
    playSound(ref, someoneWon ? GameSound.win : GameSound.results);
  }

  void _home() {
    ref.read(charadesProvider.notifier).clear();
    goBackOrHome(context);
  }

  void _playAgain() {
    ref.read(charadesProvider.notifier).playAgain();
    context.pushReplacement(AppRoutes.charadesPlay);
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(charadesProvider);
    if (game == null) return const SizedBox.shrink();
    final winners = CharadesRules.winners(game);
    final teams = [...CharadesTeam.values]
      ..sort((a, b) => game.scoreOf(b).compareTo(game.scoreOf(a)));

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _home();
      },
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
                      Entrance(child: _WinnerBanner(winners: winners)),
                      const SizedBox(height: AppSpacing.sm),
                      Entrance(index: 1, child: _BestActor(game: game)),
                      const SizedBox(height: AppSpacing.sm),
                      for (final (place, team) in teams.indexed) ...[
                        Entrance(
                          index: place + 2,
                          child: _TeamCard(
                            game: game,
                            team: team,
                            won: winners.contains(team),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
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
                      GameButton(
                        label: 'Play Again',
                        icon: Icons.replay_rounded,
                        compact: true,
                        onPressed: _playAgain,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      GameButton(
                        label: 'Return Home',
                        icon: Icons.home_rounded,
                        style: GameButtonStyle.sky,
                        compact: true,
                        onPressed: _home,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (winners.isNotEmpty)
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
  const _WinnerBanner({required this.winners});

  final List<CharadesTeam> winners;

  @override
  Widget build(BuildContext context) {
    final String headline;
    if (winners.isEmpty) {
      headline = 'Game over!';
    } else if (winners.length > 1) {
      headline = "It's a tie!";
    } else {
      headline = '${winners.single.emoji} ${winners.single.label} wins!';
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
            winners.isEmpty
                ? 'Nobody guessed a movie this time.'
                : 'The most movies guessed, and the quickest',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _BestActor extends StatelessWidget {
  const _BestActor({required this.game});

  final CharadesGame game;

  @override
  Widget build(BuildContext context) {
    final best = CharadesRules.bestActors(game);
    if (best.isEmpty) return const SizedBox.shrink();
    final names = [for (final index in best) game.players[index].name];
    final points = game.players[best.first].points;
    return GameCard(
      color: AppColors.sunshine,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Row(
        children: [
          Text('🎭', style: AppText.title),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Best Actor', style: AppText.label),
                Text(
                  names.join(' & '),
                  key: const ValueKey('best-actor'),
                  style: AppText.heading,
                ),
                Text(
                  points == 1
                      ? '1 point won while acting'
                      : '$points points won while acting',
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

class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.game, required this.team, required this.won});

  final CharadesGame game;
  final CharadesTeam team;
  final bool won;

  @override
  Widget build(BuildContext context) {
    return GameCard(
      color: teamColour(team),
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (won)
                const Padding(
                  padding: EdgeInsets.only(right: AppSpacing.xxs),
                  child: Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.navy,
                    size: 28,
                  ),
                ),
              Expanded(
                child: Text(
                  '${team.emoji} ${team.label}',
                  style: AppText.heading,
                ),
              ),
              Text(
                '${game.scoreOf(team)}',
                key: ValueKey('final-${team.name}'),
                style: AppText.title,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (final index in game.membersOf(team))
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xxs),
              child: Row(
                children: [
                  PlayerAvatar(
                    index: game.players[index].avatarIndex,
                    size: 40,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      game.players[index].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label,
                    ),
                  ),
                  Text(_acted(game.players[index]), style: AppText.bodySmall),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _acted(CharadesPlayer player) {
    final turns = player.turns == 1 ? '1 turn' : '${player.turns} turns';
    return '$turns · ${player.points} pts';
  }
}
