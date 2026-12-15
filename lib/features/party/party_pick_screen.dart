import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_screen.dart';
import '../../services/party/party_providers.dart';
import '../../services/party/party_service.dart';
import '../../services/rules/party_games.dart';
import '../../services/sound_service.dart';
import '../hub/game_catalog.dart';
import '../hub/game_grid.dart';

/// The host picks the room's next game from the grid. Games the room is
/// too small for are greyed out. While the host is here, friends see that
/// they are choosing.
class PartyPickScreen extends ConsumerStatefulWidget {
  const PartyPickScreen({super.key});

  @override
  ConsumerState<PartyPickScreen> createState() => _PartyPickScreenState();
}

class _PartyPickScreenState extends ConsumerState<PartyPickScreen> {
  // Kept from the start, because `ref` can't be used once the screen goes.
  late final PartyService _service = ref.read(partyServiceProvider);

  @override
  void initState() {
    super.initState();
    unawaited(_service.setPicking(true));
  }

  @override
  void dispose() {
    // Back out without picking, and friends stop waiting. Picking a game
    // clears this anyway.
    unawaited(_service.setPicking(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = ref.watch(partyRoomProvider);
    if (room == null) return const SizedBox.shrink();
    final here = room.players.where((p) => !room.isAway(p.id)).length;

    return GameScreen(
      title: 'Pick a Game',
      alignTop: true,
      onBack: () => goBackOrHome(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            here == 1 ? '1 player in the room' : '$here players in the room',
            textAlign: TextAlign.center,
            style: AppText.body,
          ),
          const SizedBox(height: AppSpacing.md),
          GameGrid(
            games: GameCatalog.partyGames,
            blockedBy: (game) {
              final needed = PartyGames.minPlayers(game.id);
              return here < needed ? 'Needs $needed players' : null;
            },
            onOpen: (game) {
              playSoundFrom(context, GameSound.tap);
              context.push(AppRoutes.partySettingsFor(game.id));
            },
          ),
        ],
      ),
    );
  }
}
