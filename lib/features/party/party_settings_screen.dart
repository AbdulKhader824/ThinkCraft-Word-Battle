import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../models/bomb_room.dart';
import '../../models/category.dart';
import '../../models/drawing_room.dart';
import '../../models/game_settings.dart';
import '../../models/impostor_room.dart';
import '../../models/most_likely_room.dart';
import '../../services/party/party_providers.dart';
import '../../services/rules/party_games.dart';
import '../hub/game_catalog.dart';
import 'topic_pickers.dart';
import '../lobby/room_form_widgets.dart';

/// The host sets up the game they picked for the room: only the game's own
/// settings, since who is playing is already settled by the room.
class PartySettingsScreen extends ConsumerStatefulWidget {
  const PartySettingsScreen({super.key, required this.game});

  /// The game's id, such as 'pass_the_bomb'.
  final String game;

  @override
  ConsumerState<PartySettingsScreen> createState() =>
      _PartySettingsScreenState();
}

class _PartySettingsScreenState extends ConsumerState<PartySettingsScreen> {
  /// The settings as the game sends them between phones. Starts from what
  /// the room already has for this game, or the game's standard settings.
  late Map<String, Object?> _settings = _start();

  Map<String, Object?> _start() {
    final room = ref.read(partyRoomProvider);
    final current = room?.settings;
    if (room?.game == widget.game && current != null) return {...current};
    return PartyGames.defaults(widget.game);
  }

  void _set(Map<String, Object?> settings) =>
      setState(() => _settings = settings);

  Future<void> _choose() async {
    await ref.read(partyServiceProvider).pickGame(widget.game, _settings);
    if (mounted) context.go(AppRoutes.partyLobby);
  }

  String get _name => GameCatalog.byId(widget.game).name;

  @override
  Widget build(BuildContext context) {
    return GameScreen(
      title: _name,
      alignTop: true,
      onBack: () => goBackOrHome(context),
      bottom: GameButton(
        label: 'Play This Game',
        icon: Icons.check_circle_rounded,
        onPressed: _choose,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameCard(
            sticker: SvgPicture.asset(AppAssets.star, width: 44),
            foldedCorner: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _fields(),
            ),
          ),
          // Clues are said out loud, so friends far away need a call.
          if (widget.game == PartyGames.theImpostor &&
              ref.read(partyServiceProvider).isOnline) ...[
            const SizedBox(height: AppSpacing.md),
            const VoiceCallNote(),
          ],
          const SizedBox(height: AppSpacing.xs),
          Center(
            child: TextButton.icon(
              key: const ValueKey('party-how-to-play'),
              onPressed: () => context.push(howToPlayRoute(widget.game)),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.navy,
                minimumSize: const Size(0, AppSizes.minTapTarget),
              ),
              icon: const Icon(Icons.menu_book_rounded),
              label: Text(
                'How to Play',
                style: AppText.bodySmall.copyWith(
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Each game's How to Play screen.
  static String howToPlayRoute(String game) => switch (game) {
    PartyGames.wordBattle => AppRoutes.howToPlay,
    PartyGames.guessTheDrawing => AppRoutes.drawingHowToPlay,
    PartyGames.theImpostor => AppRoutes.impostorHowToPlay,
    PartyGames.mostLikelyTo => AppRoutes.mostLikelyHowToPlay,
    PartyGames.passTheBomb => AppRoutes.bombHowToPlay,
    _ => throw ArgumentError.value(game, 'game'),
  };

  List<Widget> _fields() {
    const gap = SizedBox(height: AppSpacing.lg);
    switch (widget.game) {
      case PartyGames.wordBattle:
        final s = PartyGames.wordBattleSettings(_settings);
        GameSettings change({
          int? rounds,
          int? answerSeconds,
          Set<Category>? categories,
          AnswerCheck? answerCheck,
        }) => GameSettings(
          rounds: rounds ?? s.rounds,
          answerSeconds: answerSeconds ?? s.answerSeconds,
          categories: categories ?? s.categories,
          answerCheck: answerCheck ?? s.answerCheck,
          botLevel: s.botLevel,
        );
        return [
          PlainNumberPicker(
            label: 'How many rounds?',
            options: GameSettings.roundOptions,
            selected: s.rounds,
            onChanged: (v) =>
                _set(PartyGames.encodeWordBattle(change(rounds: v))),
            keyPrefix: 'round-count',
            unit: 'rounds',
          ),
          gap,
          PlainNumberPicker(
            label: 'Time to answer',
            options: GameSettings.answerSecondsOptions,
            selected: s.answerSeconds,
            onChanged: (v) =>
                _set(PartyGames.encodeWordBattle(change(answerSeconds: v))),
            keyPrefix: 'answer-time',
            unit: 'seconds',
            suffix: 's',
          ),
          gap,
          CategoryPicker(
            selected: s.categories.toSet(),
            onChanged: (v) =>
                _set(PartyGames.encodeWordBattle(change(categories: v))),
          ),
          gap,
          AnswerCheckPicker(
            selected: s.answerCheck,
            onChanged: (v) =>
                _set(PartyGames.encodeWordBattle(change(answerCheck: v))),
          ),
        ];
      case PartyGames.guessTheDrawing:
        final s = PartyGames.drawingSettings(_settings);
        DrawingSettings change({int? rounds, int? seconds, WordLevel? level}) =>
            DrawingSettings(
              rounds: rounds ?? s.rounds,
              drawSeconds: seconds ?? s.drawSeconds,
              wordLevel: level ?? s.wordLevel,
            );
        return [
          PlainNumberPicker(
            label: 'How many rounds?',
            options: DrawingSettings.roundOptions,
            selected: s.rounds,
            onChanged: (v) => _set(PartyGames.encodeDrawing(change(rounds: v))),
            keyPrefix: 'round-count',
            unit: 'rounds',
          ),
          gap,
          PlainNumberPicker(
            label: 'Time to draw',
            options: DrawingSettings.drawSecondsOptions,
            selected: s.drawSeconds,
            onChanged: (v) =>
                _set(PartyGames.encodeDrawing(change(seconds: v))),
            keyPrefix: 'draw-time',
            unit: 'seconds',
            suffix: 's',
          ),
          gap,
          WordLevelPicker(
            selected: s.wordLevel,
            onChanged: (v) => _set(PartyGames.encodeDrawing(change(level: v))),
          ),
        ];
      case PartyGames.theImpostor:
        final s = PartyGames.impostorSettings(_settings);
        ImpostorSettings change({
          int? rounds,
          int? seconds,
          int? turns,
          Set<ImpostorTopic>? topics,
        }) => ImpostorSettings(
          rounds: rounds ?? s.rounds,
          clueSeconds: seconds ?? s.clueSeconds,
          clueTurns: turns ?? s.clueTurns,
          topics: topics ?? s.topics,
        );
        return [
          PlainNumberPicker(
            label: 'How many rounds?',
            options: ImpostorSettings.roundOptions,
            selected: s.rounds,
            onChanged: (v) =>
                _set(PartyGames.encodeImpostor(change(rounds: v))),
            keyPrefix: 'round-count',
            unit: 'rounds',
          ),
          gap,
          PlainNumberPicker(
            label: 'Time for each clue',
            options: ImpostorSettings.clueSecondsOptions,
            selected: s.clueSeconds,
            onChanged: (v) =>
                _set(PartyGames.encodeImpostor(change(seconds: v))),
            keyPrefix: 'clue-time',
            unit: 'seconds',
            suffix: 's',
          ),
          gap,
          PlainNumberPicker(
            label: 'Clue turns each',
            options: ImpostorSettings.clueTurnsOptions,
            selected: s.clueTurns,
            onChanged: (v) => _set(PartyGames.encodeImpostor(change(turns: v))),
            keyPrefix: 'clue-turns',
            unit: 'turns',
          ),
          gap,
          TopicPicker(
            selected: s.topics,
            onChanged: (v) =>
                _set(PartyGames.encodeImpostor(change(topics: v))),
          ),
        ];
      case PartyGames.mostLikelyTo:
        final s = PartyGames.mostLikelySettings(_settings);
        return [
          PlainNumberPicker(
            label: 'How many questions?',
            options: MostLikelySettings.questionOptions,
            selected: s.questions,
            onChanged: (v) => _set(
              PartyGames.encodeMostLikely(
                MostLikelySettings(questions: v, topics: s.topics),
              ),
            ),
            keyPrefix: 'question-count',
            unit: 'questions',
          ),
          gap,
          QuestionTopicPicker(
            selected: s.topics,
            onChanged: (v) => _set(
              PartyGames.encodeMostLikely(
                MostLikelySettings(questions: s.questions, topics: v),
              ),
            ),
          ),
        ];
      case PartyGames.passTheBomb:
        final s = PartyGames.bombSettings(_settings);
        return [
          PlainNumberPicker(
            label: 'How many lives each?',
            options: BombSettings.livesOptions,
            selected: s.lives,
            onChanged: (v) => _set(
              PartyGames.encodeBomb(BombSettings(lives: v, level: s.level)),
            ),
            keyPrefix: 'lives',
            unit: 'lives',
          ),
          gap,
          PuzzleLevelPicker(
            selected: s.level,
            onChanged: (v) => _set(
              PartyGames.encodeBomb(BombSettings(lives: s.lives, level: v)),
            ),
          ),
        ];
      default:
        return const [];
    }
  }
}
