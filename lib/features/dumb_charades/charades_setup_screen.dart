import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_card.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/game_text_field.dart';
import '../../models/charades_game.dart';
import '../../services/charades_providers.dart';
import '../../services/profile_store.dart';
import '../../services/rules/charades_rules.dart';
import '../../services/rules/room_input_rules.dart';
import '../lobby/room_form_widgets.dart';

/// The players and their teams, rounds, time and movies, then Start.
class CharadesSetupScreen extends ConsumerStatefulWidget {
  const CharadesSetupScreen({super.key});

  @override
  ConsumerState<CharadesSetupScreen> createState() =>
      _CharadesSetupScreenState();
}

class _CharadesSetupScreenState extends ConsumerState<CharadesSetupScreen> {
  final _nameController = TextEditingController();

  /// Each player and their team, in the order they were added.
  late final List<(String, CharadesTeam)> _players = [
    if (RoomInputRules.validateName(ref.read(profileProvider).name) == null)
      (
        RoomInputRules.cleanName(ref.read(profileProvider).name),
        CharadesTeam.mango,
      ),
  ];
  int _rounds = CharadesSettings.defaultRounds;
  int _seconds = CharadesSettings.defaultTurnSeconds;
  MovieEra _era = MovieEra.mix;
  String? _nameError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _full => _players.length >= CharadesGame.maxPlayers;

  int _sizeOf(CharadesTeam team) =>
      _players.where((player) => player.$2 == team).length;

  void _addName() {
    final error = RoomInputRules.validateName(_nameController.text);
    final name = RoomInputRules.cleanName(_nameController.text);
    String? problem = error;
    final same = _players.where(
      (other) => other.$1.toLowerCase() == name.toLowerCase(),
    );
    if (problem == null && same.isNotEmpty) {
      problem = '${same.first.$1} is already playing.';
    }
    if (problem == null && _full) {
      problem = 'That\'s the most players: ${CharadesGame.maxPlayers}.';
    }
    setState(() {
      _nameError = problem;
      if (problem == null) {
        // New players join the smaller team.
        final team = _sizeOf(CharadesTeam.coconut) < _sizeOf(CharadesTeam.mango)
            ? CharadesTeam.coconut
            : CharadesTeam.mango;
        _players.add((name, team));
        _nameController.clear();
      }
    });
  }

  void _switchTeam(String name) {
    setState(() {
      final place = _players.indexWhere((player) => player.$1 == name);
      final (_, team) = _players[place];
      _players[place] = (name, team.other);
    });
  }

  void _shuffle() {
    final random = ref.read(charadesRandomProvider);
    final teams = CharadesRules.shuffleTeams(_players.length, random);
    setState(() {
      for (final (index, (name, _)) in [..._players].indexed) {
        _players[index] = (name, teams[index]);
      }
    });
  }

  void _start() {
    ref
        .read(charadesProvider.notifier)
        .start(
          [for (final player in _players) player.$1],
          [for (final player in _players) player.$2],
          CharadesSettings(rounds: _rounds, turnSeconds: _seconds, era: _era),
        );
    context.pushReplacement(AppRoutes.charadesPlay);
  }

  @override
  Widget build(BuildContext context) {
    final problem = CharadesRules.teamProblem(_players.length, [
      for (final player in _players) player.$2,
    ]);
    return GameScreen(
      title: 'Teams',
      onBack: () => goBackOrHome(context),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (problem != null) ...[
            Text(
              problem,
              key: const ValueKey('team-problem'),
              textAlign: TextAlign.center,
              style: AppText.body,
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          GameButton(
            label: 'Start',
            icon: Icons.play_arrow_rounded,
            onPressed: problem != null ? null : _start,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Who is playing? '
                  '(${_players.length} of ${CharadesGame.maxPlayers})',
                  style: AppText.label,
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: GameTextField(
                        hint: 'Type a name',
                        controller: _nameController,
                        textInputAction: TextInputAction.done,
                        enabled: !_full,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(
                            RoomInputRules.maxNameLength,
                          ),
                        ],
                        onSubmitted: (_) => _addName(),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    SizedBox(
                      width: 104,
                      child: GameButton(
                        key: const ValueKey('add-player'),
                        label: 'Add',
                        icon: Icons.person_add_rounded,
                        compact: true,
                        style: GameButtonStyle.sky,
                        onPressed: _full ? null : _addName,
                      ),
                    ),
                  ],
                ),
                if (_nameError != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _nameError!,
                    style: AppText.bodySmall.copyWith(color: AppColors.invalid),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                for (final team in CharadesTeam.values) ...[
                  _TeamBox(
                    team: team,
                    names: [
                      for (final (name, each) in _players)
                        if (each == team) name,
                    ],
                    onSwitch: _switchTeam,
                    onRemove: (name) => setState(
                      () => _players.removeWhere((each) => each.$1 == name),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
                Text(
                  'Tap a name to move them to the other team.',
                  style: AppText.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                GameButton(
                  key: const ValueKey('shuffle-teams'),
                  label: 'Shuffle teams',
                  icon: Icons.shuffle_rounded,
                  style: GameButtonStyle.lavender,
                  compact: true,
                  onPressed: _players.length < 2 ? null : _shuffle,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          GameCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NumberPicker(
                  label: 'How many rounds?',
                  options: CharadesSettings.roundOptions,
                  selected: _rounds,
                  onChanged: (rounds) => setState(() => _rounds = rounds),
                  keyPrefix: 'round-count',
                  unit: 'rounds',
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Each round, both teams act once.',
                  style: AppText.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                NumberPicker(
                  label: 'Time to act',
                  options: CharadesSettings.turnSecondsOptions,
                  selected: _seconds,
                  onChanged: (seconds) => setState(() => _seconds = seconds),
                  keyPrefix: 'turn-seconds',
                  unit: 'seconds',
                  suffix: 's',
                  tileWidth: 72,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Which movies?', style: AppText.label),
                const SizedBox(height: AppSpacing.xs),
                for (final era in MovieEra.values) ...[
                  _EraOption(
                    key: ValueKey('era-${era.name}'),
                    era: era,
                    selected: era == _era,
                    onTap: () => setState(() => _era = era),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A team's players. Tapping a name moves them to the other team.
class _TeamBox extends StatelessWidget {
  const _TeamBox({
    required this.team,
    required this.names,
    required this.onSwitch,
    required this.onRemove,
  });

  final CharadesTeam team;
  final List<String> names;
  final ValueChanged<String> onSwitch;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: ValueKey('team-${team.name}'),
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        color: teamColour(team).withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppRadius.small),
        border: Border.all(color: AppColors.outline, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${team.emoji} ${team.label} (${names.length})',
            style: AppText.label,
          ),
          const SizedBox(height: AppSpacing.xxs),
          if (names.isEmpty)
            Text('Nobody yet', style: AppText.bodySmall)
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final name in names)
                  InputChip(
                    key: ValueKey('player-$name'),
                    label: Text(name, style: AppText.label),
                    tooltip: 'Move $name to ${team.other.label}',
                    backgroundColor: AppColors.surface,
                    deleteIcon: const Icon(Icons.close_rounded, size: 20),
                    deleteButtonTooltipMessage: 'Remove $name',
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onPressed: () => onSwitch(name),
                    onDeleted: () => onRemove(name),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Each team's colour.
Color teamColour(CharadesTeam team) => switch (team) {
  CharadesTeam.mango => AppColors.sunshine,
  CharadesTeam.coconut => AppColors.mint,
};

class _EraOption extends StatelessWidget {
  const _EraOption({
    super.key,
    required this.era,
    required this.selected,
    required this.onTap,
  });

  final MovieEra era;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.small);
    return Semantics(
      button: true,
      selected: selected,
      label: '${era.label}. ${era.detail}',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.mint : AppColors.background,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: selected ? AppColors.navy : AppColors.outline,
                width: selected ? 3 : 2,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(era.label, style: AppText.label),
                      Text(era.detail, style: AppText.bodySmall),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.navy,
                    size: 28,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
