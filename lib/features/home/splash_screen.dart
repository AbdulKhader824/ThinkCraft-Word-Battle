import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/title_3d.dart';
import '../../models/category.dart';
import '../../services/sound_service.dart';
import '../gameplay/category_style.dart';
import '../hub/game_catalog.dart';

/// The pals, the name and a loading bar that fills as the pictures load.
///
/// It moves on to the hub once everything has loaded and [minimumTime] has
/// passed, or after [displayTime] at the latest, so a picture that never
/// loads can't hold the app up.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  /// The shortest time the splash shows, so it doesn't just flash past.
  static const minimumTime = Duration(milliseconds: 1500);

  /// The longest time the splash shows.
  static const displayTime = Duration(milliseconds: 3000);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final Timer _minimum;
  late final Timer _longest;
  bool _minimumPassed = false;
  bool _left = false;
  int _total = 0;
  int _loaded = 0;

  double get _progress => _total == 0 ? 0 : _loaded / _total;

  @override
  void initState() {
    super.initState();
    _minimum = Timer(SplashScreen.minimumTime, () {
      _minimumPassed = true;
      _leaveWhenReady();
    });
    _longest = Timer(SplashScreen.displayTime, _leave);
  }

  bool _warmed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_warmed) return;
    _warmed = true;
    _warmUp();
  }

  /// Loads the pictures used later while the splash is showing, so screens
  /// don't stutter or pop in the first time they open.
  void _warmUp() {
    // Creating the sound player loads every sound, so even the first swipe
    // or tap is heard.
    try {
      ProviderScope.containerOf(
        context,
        listen: false,
      ).read(soundPlayerProvider);
    } on StateError {
      // Shown outside the app, as in some widget tests: nothing to load.
    }
    final loads = <Future<void>>[
      for (final category in Category.values)
        precacheImage(
          AssetImage(category.picture),
          context,
          onError: (_, _) {},
        ),
      // The first few game cards are on screen as soon as the hub opens.
      for (final game in GameCatalog.games.take(3))
        precacheImage(AssetImage(game.picture), context, onError: (_, _) {}),
      for (final path in [
        ...AppAssets.stickers,
        ...AppAssets.characters,
        AppAssets.tilo,
      ])
        _loadSvg(path),
    ];
    _total = loads.length;
    for (final load in loads) {
      load.catchError((Object _) {}).whenComplete(() {
        if (!mounted) return;
        setState(() => _loaded++);
        _leaveWhenReady();
      });
    }
  }

  Future<void> _loadSvg(String path) {
    final loader = SvgAssetLoader(path);
    return svg.cache.putIfAbsent(
      loader.cacheKey(null),
      () => loader.loadBytes(null),
    );
  }

  void _leaveWhenReady() {
    if (_minimumPassed && _loaded >= _total) _leave();
  }

  void _leave() {
    if (_left || !mounted) return;
    _left = true;
    context.go(AppRoutes.home);
  }

  @override
  void dispose() {
    _minimum.cancel();
    _longest.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return GameFrame(
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: reduceMotion ? 1 : 0.7, end: 1),
                  duration: AppDurations.slow,
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  // Shrinks on small phones with large text, since nothing
                  // scrolls.
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: _Brand(),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.xl,
            ),
            child: _LoadingPill(progress: _progress),
          ),
        ],
      ),
    );
  }
}

/// The pals, the name with its star, and the tagline.
class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _FloatingPals(),
        const SizedBox(height: AppSpacing.md),
        Stack(
          clipBehavior: Clip.none,
          children: [
            Title3D(
              AppStrings.appName,
              style: AppText.display,
              textAlign: TextAlign.center,
              outlineWidth: 3,
            ),
            // A star resting on the second P, as on the app's artwork.
            Positioned(
              top: -AppSpacing.md,
              right: 62,
              child: SvgPicture.asset(
                AppAssets.star,
                width: 30,
                excludeFromSemantics: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          AppStrings.tagline,
          textAlign: TextAlign.center,
          style: AppText.body,
        ),
      ],
    );
  }
}

/// The three pals, bobbing gently on a soft glow (still with reduced
/// motion).
class _FloatingPals extends StatefulWidget {
  const _FloatingPals();

  static const width = 300.0;

  @override
  State<_FloatingPals> createState() => _FloatingPalsState();
}

class _FloatingPalsState extends State<_FloatingPals>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _bob.stop();
    } else if (!_bob.isAnimating) {
      _bob.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final picture = Image.asset(
      AppAssets.pals,
      width: _FloatingPals.width,
      semanticLabel: '${AppStrings.appName} pals',
    );
    return SizedBox(
      width: _FloatingPals.width + AppSpacing.xl,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            colors: [
              AppColors.surface.withValues(alpha: 0.55),
              AppColors.surface.withValues(alpha: 0),
            ],
          ),
        ),
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _bob,
            builder: (context, child) => Transform.translate(
              offset: Offset(
                0,
                AppSpacing.xs * Curves.easeInOut.transform(_bob.value) -
                    AppSpacing.xxs,
              ),
              child: child,
            ),
            child: picture,
          ),
        ),
      ),
    );
  }
}

/// "Loading party games..." over a bar that fills from sunshine to mint.
class _LoadingPill extends StatelessWidget {
  const _LoadingPill({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          boxShadow: [
            BoxShadow(
              color: AppColors.navy.withValues(alpha: 0.12),
              blurRadius: AppSpacing.md,
              offset: const Offset(0, AppSpacing.xxs),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '🎲 ${AppStrings.loading}',
                textAlign: TextAlign.center,
                style: AppText.bodySmall.copyWith(color: AppColors.navy),
              ),
              const SizedBox(height: AppSpacing.xs),
              Semantics(
                label: AppStrings.loading,
                value: '${(progress * 100).round()}%',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: SizedBox(
                    height: 10,
                    child: ColoredBox(
                      color: AppColors.navy.withValues(alpha: 0.1),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: progress),
                        duration: AppDurations.medium,
                        builder: (context, value, _) => Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: value.clamp(0, 1),
                            heightFactor: 1,
                            child: const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [AppColors.sunshine, AppColors.mint],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
