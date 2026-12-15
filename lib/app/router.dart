import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/drawing/drawing_create_screen.dart';
import '../features/drawing/drawing_home_screen.dart';
import '../features/drawing/drawing_how_to_play_screen.dart';
import '../features/drawing/drawing_lobby_screen.dart';
import '../features/drawing/drawing_play_screen.dart';
import '../features/drawing/drawing_results_screen.dart';
import '../features/gameplay/answer_screen.dart';
import '../features/gameplay/letter_selection_screen.dart';
import '../features/home/word_battle_screen.dart';
import '../features/impostor/impostor_create_screen.dart';
import '../features/impostor/impostor_home_screen.dart';
import '../features/impostor/impostor_how_to_play_screen.dart';
import '../features/impostor/impostor_lobby_screen.dart';
import '../features/impostor/impostor_play_screen.dart';
import '../features/impostor/impostor_results_screen.dart';
import '../features/most_likely/most_likely_create_screen.dart';
import '../features/most_likely/most_likely_home_screen.dart';
import '../features/most_likely/most_likely_how_to_play_screen.dart';
import '../features/most_likely/most_likely_lobby_screen.dart';
import '../features/most_likely/most_likely_play_screen.dart';
import '../features/most_likely/most_likely_results_screen.dart';
import '../features/party/party_create_screen.dart';
import '../features/party/party_lobby_screen.dart';
import '../features/party/party_pick_screen.dart';
import '../features/party/party_settings_screen.dart';
import '../features/pass_the_bomb/bomb_create_screen.dart';
import '../features/pass_the_bomb/bomb_home_screen.dart';
import '../features/pass_the_bomb/bomb_how_to_play_screen.dart';
import '../features/pass_the_bomb/bomb_lobby_screen.dart';
import '../features/pass_the_bomb/bomb_play_screen.dart';
import '../features/pass_the_bomb/bomb_results_screen.dart';
import '../features/dumb_charades/charades_home_screen.dart';
import '../features/dumb_charades/charades_how_to_play_screen.dart';
import '../features/dumb_charades/charades_play_screen.dart';
import '../features/dumb_charades/charades_results_screen.dart';
import '../features/dumb_charades/charades_setup_screen.dart';
import '../features/truth_or_dare/truth_or_dare_home_screen.dart';
import '../features/truth_or_dare/truth_or_dare_how_to_play_screen.dart';
import '../features/truth_or_dare/truth_or_dare_play_screen.dart';
import '../features/truth_or_dare/truth_or_dare_results_screen.dart';
import '../features/truth_or_dare/truth_or_dare_setup_screen.dart';
import '../features/home/splash_screen.dart';
import '../features/hub/game_catalog.dart';
import '../features/hub/hub_screen.dart';
import '../features/lobby/create_room_screen.dart';
import '../features/lobby/join_room_screen.dart';
import '../features/lobby/lobby_screen.dart';
import '../features/results/results_screen.dart';
import '../features/settings/how_to_play_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/validation/validation_screen.dart';
import '../models/bomb_room.dart';
import '../models/drawing_room.dart';
import '../models/game_phase.dart';
import '../models/impostor_room.dart';
import '../models/most_likely_room.dart';
import '../services/drawing/drawing_providers.dart';
import '../services/game_providers.dart';
import '../services/impostor/impostor_providers.dart';
import '../services/most_likely/most_likely_providers.dart';
import '../services/music_service.dart';
import '../services/nearby/nearby_discovery.dart';
import '../services/party/party_providers.dart';
import '../services/pass_the_bomb/bomb_providers.dart';

/// The address of every screen.
abstract final class AppRoutes {
  static const splash = '/';
  static const home = '/home';
  static const wordBattle = GameCatalog.wordBattleRoute;
  static const createRoom = '/create';
  static const joinRoom = '/join';
  static const settings = '/settings';
  static const howToPlay = '/how-to-play';
  static const lobby = '/lobby';
  static const letterSelection = '/letter';
  static const answering = '/answers';
  static const validation = '/validation';
  static const results = '/results';

  static const gameRoutes = {
    lobby,
    letterSelection,
    answering,
    validation,
    results,
  };

  // Guess the Drawing.
  static const drawing = GameCatalog.guessTheDrawingRoute;
  static const drawingCreate = '$drawing/create';
  static const drawingJoin = '$drawing/join';
  static const drawingHowToPlay = '$drawing/how-to-play';
  static const drawingLobby = '$drawing/lobby';
  static const drawingPlay = '$drawing/play';
  static const drawingResults = '$drawing/results';

  static const drawingGameRoutes = {drawingLobby, drawingPlay, drawingResults};

  // The Impostor.
  static const impostor = GameCatalog.theImpostorRoute;
  static const impostorCreate = '$impostor/create';
  static const impostorJoin = '$impostor/join';
  static const impostorHowToPlay = '$impostor/how-to-play';
  static const impostorLobby = '$impostor/lobby';
  static const impostorPlay = '$impostor/play';
  static const impostorResults = '$impostor/results';

  static const impostorGameRoutes = {
    impostorLobby,
    impostorPlay,
    impostorResults,
  };

  // Most Likely To...
  static const mostLikely = GameCatalog.mostLikelyToRoute;
  static const mostLikelyCreate = '$mostLikely/create';
  static const mostLikelyJoin = '$mostLikely/join';
  static const mostLikelyHowToPlay = '$mostLikely/how-to-play';
  static const mostLikelyLobby = '$mostLikely/lobby';
  static const mostLikelyPlay = '$mostLikely/play';
  static const mostLikelyResults = '$mostLikely/results';

  static const mostLikelyGameRoutes = {
    mostLikelyLobby,
    mostLikelyPlay,
    mostLikelyResults,
  };

  // Truth or Dare, on one phone.
  static const truthOrDare = GameCatalog.truthOrDareRoute;
  static const truthOrDareSetup = '$truthOrDare/players';
  static const truthOrDareHowToPlay = '$truthOrDare/how-to-play';
  static const truthOrDarePlay = '$truthOrDare/play';
  static const truthOrDareResults = '$truthOrDare/results';
  static const truthOrDareGameRoutes = {truthOrDarePlay, truthOrDareResults};

  // Pass the Bomb.
  static const bomb = GameCatalog.passTheBombRoute;
  static const bombCreate = '$bomb/create';
  static const bombJoin = '$bomb/join';
  static const bombHowToPlay = '$bomb/how-to-play';
  static const bombLobby = '$bomb/lobby';
  static const bombPlay = '$bomb/play';
  static const bombResults = '$bomb/results';
  static const bombGameRoutes = {bombLobby, bombPlay, bombResults};

  // Dumb Charades, on one phone.
  static const charades = GameCatalog.dumbCharadesRoute;
  static const charadesSetup = '$charades/teams';
  static const charadesHowToPlay = '$charades/how-to-play';
  static const charadesPlay = '$charades/play';
  static const charadesResults = '$charades/results';
  static const charadesGameRoutes = {charadesPlay, charadesResults};

  // The Party Room: one room for every game.
  static const party = '/party';
  static const partyCreate = '$party/create';
  static const partyLobby = '$party/lobby';
  static const partyPick = '$party/pick';
  static const partySettings = '$party/settings';

  /// The settings screen for the game the host picked, by its id.
  static String partySettingsFor(String game) => '$partySettings/$game';

  /// Screens for being in a Party Room: the lobby, and the host's picking.
  static bool isPartyRoomRoute(String location) =>
      location == partyLobby ||
      location == partyPick ||
      location.startsWith('$partySettings/');
}

/// The tune for a screen: each game's own once the game has started (its
/// lobby and on), and the menu tune everywhere else.
GameMusic musicForRoute(String path) {
  if (AppRoutes.gameRoutes.contains(path)) return GameMusic.wordBattle;
  if (AppRoutes.drawingGameRoutes.contains(path)) {
    return GameMusic.guessTheDrawing;
  }
  if (AppRoutes.impostorGameRoutes.contains(path)) return GameMusic.theImpostor;
  if (AppRoutes.mostLikelyGameRoutes.contains(path)) {
    return GameMusic.mostLikelyTo;
  }
  if (AppRoutes.truthOrDareGameRoutes.contains(path)) {
    return GameMusic.truthOrDare;
  }
  if (AppRoutes.bombGameRoutes.contains(path)) return GameMusic.passTheBomb;
  if (AppRoutes.charadesGameRoutes.contains(path)) {
    return GameMusic.dumbCharades;
  }
  return GameMusic.menu;
}

/// Like [gameRedirect], for the Party Room: while in one, its lobby is the
/// place to be. Returns null when the Party Room has nothing to say about
/// [location].
String? partyRedirect(String location, {required bool inRoom}) {
  if (!inRoom) {
    return AppRoutes.isPartyRoomRoute(location) ? AppRoutes.home : null;
  }
  return AppRoutes.isPartyRoomRoute(location) ? null : AppRoutes.partyLobby;
}

/// The Pass the Bomb screen for each stage of its game. The fuse and the
/// boom share one screen; results have their own.
String routeForBombPhase(BombPhase phase) {
  return switch (phase) {
    BombPhase.lobby => AppRoutes.bombLobby,
    BombPhase.results => AppRoutes.bombResults,
    _ => AppRoutes.bombPlay,
  };
}

/// Like [gameRedirect], for Pass the Bomb. Returns null when that game has
/// nothing to say about [location].
String? bombRedirect(String location, BombPhase? phase) {
  if (phase == null) {
    return AppRoutes.bombGameRoutes.contains(location) ? AppRoutes.home : null;
  }
  final target = routeForBombPhase(phase);
  return location == target ? null : target;
}

/// The Most Likely To... screen for each stage of its game. The vote and
/// the reveal share one screen; results have their own.
String routeForMostLikelyPhase(MostLikelyPhase phase) {
  return switch (phase) {
    MostLikelyPhase.lobby => AppRoutes.mostLikelyLobby,
    MostLikelyPhase.results => AppRoutes.mostLikelyResults,
    _ => AppRoutes.mostLikelyPlay,
  };
}

/// Like [gameRedirect], for Most Likely To... Returns null when that game
/// has nothing to say about [location].
String? mostLikelyRedirect(String location, MostLikelyPhase? phase) {
  if (phase == null) {
    return AppRoutes.mostLikelyGameRoutes.contains(location)
        ? AppRoutes.home
        : null;
  }
  final target = routeForMostLikelyPhase(phase);
  return location == target ? null : target;
}

/// The Impostor screen for each stage of its game. Every stage of a round
/// shares one screen; results have their own.
String routeForImpostorPhase(ImpostorPhase phase) {
  return switch (phase) {
    ImpostorPhase.lobby => AppRoutes.impostorLobby,
    ImpostorPhase.results => AppRoutes.impostorResults,
    _ => AppRoutes.impostorPlay,
  };
}

/// Like [gameRedirect], for The Impostor. Returns null when the Impostor
/// game has nothing to say about [location].
String? impostorRedirect(String location, ImpostorPhase? phase) {
  if (phase == null) {
    return AppRoutes.impostorGameRoutes.contains(location)
        ? AppRoutes.home
        : null;
  }
  final target = routeForImpostorPhase(phase);
  return location == target ? null : target;
}

/// The Guess the Drawing screen for each stage of its game. Picking a word,
/// drawing and the turn's result share one screen, so the drawing stays
/// put between them.
String routeForDrawingPhase(DrawingPhase phase) {
  return switch (phase) {
    DrawingPhase.lobby => AppRoutes.drawingLobby,
    DrawingPhase.choosing ||
    DrawingPhase.drawing ||
    DrawingPhase.turnResult => AppRoutes.drawingPlay,
    DrawingPhase.results => AppRoutes.drawingResults,
  };
}

/// Like [gameRedirect], for Guess the Drawing. Returns null when the
/// drawing game has nothing to say about [location].
String? drawingRedirect(String location, DrawingPhase? phase) {
  if (phase == null) {
    return AppRoutes.drawingGameRoutes.contains(location)
        ? AppRoutes.home
        : null;
  }
  final target = routeForDrawingPhase(phase);
  return location == target ? null : target;
}

/// The screen for each stage of the game.
String routeForPhase(GamePhase phase) {
  return switch (phase) {
    GamePhase.lobby => AppRoutes.lobby,
    GamePhase.letterSelection => AppRoutes.letterSelection,
    GamePhase.answering => AppRoutes.answering,
    GamePhase.validating => AppRoutes.validation,
    GamePhase.results => AppRoutes.results,
  };
}

/// Decides where the app should be. During a game, the game's phase chooses
/// the screen. With no game, game screens send the player home.
String? gameRedirect(String location, GamePhase? phase) {
  if (phase == null) {
    return AppRoutes.gameRoutes.contains(location) ? AppRoutes.home : null;
  }
  final target = routeForPhase(phase);
  return location == target ? null : target;
}

/// Goes back a screen, or home if there is nothing to go back to. That can
/// happen on the web, where a screen can be opened directly from its address.
void goBackOrHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.home);
  }
}

const _pageTransition = Duration(milliseconds: 300);

Page<void> _gamePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: _pageTransition,
    reverseTransitionDuration: _pageTransition,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;

      // The new screen fades in while growing gently into place.
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

GoRoute _route(String path, Widget screen) {
  return GoRoute(
    path: path,
    pageBuilder: (context, state) => _gamePage(state, screen),
  );
}

final routerProvider = Provider<GoRouter>((ref) {
  final phase = ValueNotifier<GamePhase?>(ref.read(gameRoomProvider)?.phase);
  ref.listen(gameRoomProvider, (_, room) => phase.value = room?.phase);
  final drawingPhase = ValueNotifier<DrawingPhase?>(
    ref.read(drawingRoomProvider)?.phase,
  );
  ref.listen(
    drawingRoomProvider,
    (_, room) => drawingPhase.value = room?.phase,
  );

  final impostorPhase = ValueNotifier<ImpostorPhase?>(
    ref.read(impostorRoomProvider)?.phase,
  );
  ref.listen(
    impostorRoomProvider,
    (_, room) => impostorPhase.value = room?.phase,
  );

  final mostLikelyPhase = ValueNotifier<MostLikelyPhase?>(
    ref.read(mostLikelyRoomProvider)?.phase,
  );
  ref.listen(
    mostLikelyRoomProvider,
    (_, room) => mostLikelyPhase.value = room?.phase,
  );

  final bombPhase = ValueNotifier<BombPhase?>(
    ref.read(bombRoomProvider)?.phase,
  );
  ref.listen(bombRoomProvider, (_, room) => bombPhase.value = room?.phase);

  final inParty = ValueNotifier<bool>(ref.read(partyRoomProvider) != null);
  ref.listen(partyRoomProvider, (_, room) => inParty.value = room != null);

  final router = GoRouter(
    initialLocation: AppRoutes.splash,
    refreshListenable: Listenable.merge([
      phase,
      drawingPhase,
      impostorPhase,
      mostLikelyPhase,
      bombPhase,
      inParty,
    ]),
    redirect: (context, state) {
      final location = state.matchedLocation;
      // A drawing or Impostor game in progress decides where to be;
      // otherwise Word Battle does, and sends the other games' screens
      // home.
      if (drawingPhase.value != null) {
        if (inParty.value && drawingPhase.value == DrawingPhase.lobby) {
          return partyRedirect(location, inRoom: true);
        }
        return drawingRedirect(location, drawingPhase.value);
      }
      if (impostorPhase.value != null) {
        if (inParty.value && impostorPhase.value == ImpostorPhase.lobby) {
          return partyRedirect(location, inRoom: true);
        }
        return impostorRedirect(location, impostorPhase.value);
      }
      if (mostLikelyPhase.value != null) {
        if (inParty.value && mostLikelyPhase.value == MostLikelyPhase.lobby) {
          return partyRedirect(location, inRoom: true);
        }
        return mostLikelyRedirect(location, mostLikelyPhase.value);
      }
      if (bombPhase.value != null) {
        // A game started from a Party Room skips its own lobby: the room
        // waits while everyone's phone joins.
        if (inParty.value && bombPhase.value == BombPhase.lobby) {
          return partyRedirect(location, inRoom: true);
        }
        return bombRedirect(location, bombPhase.value);
      }
      if (inParty.value) {
        // Word Battle started from the Party Room; its lobby is skipped.
        final wordBattle = phase.value;
        if (wordBattle != null && wordBattle != GamePhase.lobby) {
          return gameRedirect(location, wordBattle);
        }
        return partyRedirect(location, inRoom: true);
      }
      return partyRedirect(location, inRoom: false) ??
          drawingRedirect(location, null) ??
          impostorRedirect(location, null) ??
          mostLikelyRedirect(location, null) ??
          bombRedirect(location, null) ??
          gameRedirect(location, phase.value);
    },
    routes: [
      _route(AppRoutes.splash, const SplashScreen()),
      _route(AppRoutes.home, const HubScreen()),
      _route(AppRoutes.wordBattle, const WordBattleScreen()),
      _route(AppRoutes.createRoom, const CreateRoomScreen()),
      _route(AppRoutes.joinRoom, const JoinRoomScreen()),
      _route(AppRoutes.settings, const SettingsScreen()),
      _route(AppRoutes.howToPlay, const HowToPlayScreen()),
      _route(AppRoutes.lobby, const LobbyScreen()),
      _route(AppRoutes.letterSelection, const LetterSelectionScreen()),
      _route(AppRoutes.answering, const AnswerScreen()),
      _route(AppRoutes.validation, const ValidationScreen()),
      _route(AppRoutes.results, const ResultsScreen()),
      _route(AppRoutes.drawing, const DrawingHomeScreen()),
      _route(AppRoutes.drawingCreate, const DrawingCreateScreen()),
      _route(
        AppRoutes.drawingJoin,
        const JoinRoomScreen(game: NearbyRoomInfo.guessTheDrawing),
      ),
      _route(AppRoutes.drawingHowToPlay, const DrawingHowToPlayScreen()),
      _route(AppRoutes.drawingLobby, const DrawingLobbyScreen()),
      _route(AppRoutes.drawingPlay, const DrawingPlayScreen()),
      _route(AppRoutes.drawingResults, const DrawingResultsScreen()),
      _route(AppRoutes.impostor, const ImpostorHomeScreen()),
      _route(AppRoutes.impostorCreate, const ImpostorCreateScreen()),
      _route(
        AppRoutes.impostorJoin,
        const JoinRoomScreen(game: NearbyRoomInfo.theImpostor),
      ),
      _route(AppRoutes.impostorHowToPlay, const ImpostorHowToPlayScreen()),
      _route(AppRoutes.impostorLobby, const ImpostorLobbyScreen()),
      _route(AppRoutes.impostorPlay, const ImpostorPlayScreen()),
      _route(AppRoutes.impostorResults, const ImpostorResultsScreen()),
      _route(AppRoutes.mostLikely, const MostLikelyHomeScreen()),
      _route(AppRoutes.mostLikelyCreate, const MostLikelyCreateScreen()),
      _route(
        AppRoutes.mostLikelyJoin,
        const JoinRoomScreen(game: NearbyRoomInfo.mostLikelyTo),
      ),
      _route(AppRoutes.mostLikelyHowToPlay, const MostLikelyHowToPlayScreen()),
      _route(AppRoutes.mostLikelyLobby, const MostLikelyLobbyScreen()),
      _route(AppRoutes.mostLikelyPlay, const MostLikelyPlayScreen()),
      _route(AppRoutes.mostLikelyResults, const MostLikelyResultsScreen()),
      _route(AppRoutes.truthOrDare, const TruthOrDareHomeScreen()),
      _route(AppRoutes.truthOrDareSetup, const TruthOrDareSetupScreen()),
      _route(
        AppRoutes.truthOrDareHowToPlay,
        const TruthOrDareHowToPlayScreen(),
      ),
      _route(AppRoutes.truthOrDarePlay, const TruthOrDarePlayScreen()),
      _route(AppRoutes.truthOrDareResults, const TruthOrDareResultsScreen()),
      _route(AppRoutes.bomb, const BombHomeScreen()),
      _route(AppRoutes.bombCreate, const BombCreateScreen()),
      _route(
        AppRoutes.bombJoin,
        const JoinRoomScreen(game: NearbyRoomInfo.passTheBomb),
      ),
      _route(AppRoutes.bombHowToPlay, const BombHowToPlayScreen()),
      _route(AppRoutes.bombLobby, const BombLobbyScreen()),
      _route(AppRoutes.bombPlay, const BombPlayScreen()),
      _route(AppRoutes.bombResults, const BombResultsScreen()),
      _route(AppRoutes.charades, const CharadesHomeScreen()),
      _route(AppRoutes.charadesSetup, const CharadesSetupScreen()),
      _route(AppRoutes.charadesHowToPlay, const CharadesHowToPlayScreen()),
      _route(AppRoutes.charadesPlay, const CharadesPlayScreen()),
      _route(AppRoutes.charadesResults, const CharadesResultsScreen()),
      _route(AppRoutes.partyCreate, const PartyCreateScreen()),
      _route(AppRoutes.partyLobby, const PartyLobbyScreen()),
      _route(AppRoutes.partyPick, const PartyPickScreen()),
      GoRoute(
        path: '${AppRoutes.partySettings}/:game',
        pageBuilder: (context, state) => _gamePage(
          state,
          PartySettingsScreen(game: state.pathParameters['game']!),
        ),
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    phase.dispose();
    drawingPhase.dispose();
    impostorPhase.dispose();
    mostLikelyPhase.dispose();
    bombPhase.dispose();
    inParty.dispose();
  });
  return router;
});
