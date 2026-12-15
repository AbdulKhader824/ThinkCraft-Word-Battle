import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../models/room.dart';
import '../services/charades_providers.dart';
import '../services/drawing/drawing_providers.dart';
import '../services/game_providers.dart';
import '../services/impostor/impostor_providers.dart';
import '../services/most_likely/most_likely_providers.dart';
import '../services/music_service.dart';
import '../services/party/party_providers.dart';
import '../services/pass_the_bomb/bomb_providers.dart';
import '../services/profile_store.dart';
import 'router.dart';

class ThinkCraftApp extends ConsumerWidget {
  const ThinkCraftApp({super.key});

  /// Large system text is supported up to this size. Beyond it, letter
  /// tiles and game cards would no longer fit on a phone.
  static const maxTextScale = 1.6;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // In a room with friends, nearby or online, the screen stays on: if the
    // host's phone slept, Android could pause the game for everyone.
    ref.listen(gameRoomProvider, (previous, next) {
      bool withFriends(Room? room) =>
          room != null && room.mode != RoomMode.practice;
      final wasOn = withFriends(previous);
      final isOn = withFriends(next);
      if (wasOn != isOn) _keepScreenOn(isOn);
    });
    // Guess the Drawing rooms are always with friends.
    ref.listen(drawingRoomProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // So are Impostor rooms.
    ref.listen(impostorRoomProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // And Most Likely To... rooms.
    ref.listen(mostLikelyRoomProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // And Pass the Bomb rooms.
    ref.listen(bombRoomProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // And Party Rooms, where friends wait between games.
    ref.listen(partyRoomProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // In Dumb Charades nobody touches the phone while the actor acts, so it
    // would fall asleep mid-turn.
    ref.listen(charadesProvider, (previous, next) {
      if ((previous == null) != (next == null)) _keepScreenOn(next != null);
    });
    // A snack bar sits above every screen, so it stays while the app goes
    // home from a room that closed.
    ref.listen(roomNoticeProvider, (_, notice) {
      if (notice == null) return;
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(notice.message)));
    });

    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      scaffoldMessengerKey: _messenger,
      title: AppStrings.appName,
      theme: AppTheme.light,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxTextScale,
        child: BackgroundMusic(router: router, child: child!),
      ),
    );
  }
}

/// Plays the tune for the screen showing ([musicForRoute]) while music is
/// on in Settings, and pauses it while the app is in the background.
class BackgroundMusic extends ConsumerStatefulWidget {
  const BackgroundMusic({super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<BackgroundMusic> createState() => _BackgroundMusicState();
}

class _BackgroundMusicState extends ConsumerState<BackgroundMusic> {
  late final AppLifecycleListener _lifecycle;
  late final MusicPlayer _music = ref.read(musicPlayerProvider);

  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_update);
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    // After the first frame, once the router knows where it is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _update();
    });
  }

  @override
  void didUpdateWidget(BackgroundMusic oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_update);
      widget.router.routerDelegate.addListener(_update);
    }
  }

  void _lifecycleChanged(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _music.resume();
      case AppLifecycleState.hidden ||
          AppLifecycleState.paused ||
          AppLifecycleState.detached:
        _music.pause();
      // A dialog or the notification shade over the app: keep playing.
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _update() {
    final on = ref.read(profileProvider).musicOn;
    // The top screen, including ones pushed on top.
    final path = widget.router.state.matchedLocation;
    _music.play(on ? musicForRoute(path) : null);
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_update);
    _lifecycle.dispose();
    _music.play(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileProvider.select((p) => p.musicOn), (_, _) => _update());
    return widget.child;
  }
}

final _messenger = GlobalKey<ScaffoldMessengerState>();

void _keepScreenOn(bool on) {
  // Tests and the web may not have the plugin; the game works without it.
  WakelockPlus.toggle(enable: on).catchError((Object _) {});
}
