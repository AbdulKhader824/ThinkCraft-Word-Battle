import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/game_button.dart';
import '../../core/widgets/game_screen.dart';
import '../../core/widgets/title_3d.dart';
import '../../services/sound_service.dart';
import 'game_catalog.dart';
import 'hub_tab_bar.dart';
import 'party_room_tab.dart';

/// The PlayPals home: one big game card at a time, swiped left and right,
/// with the chosen game's details and Play button below it.
class HubScreen extends StatefulWidget {
  const HubScreen({super.key});

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class _HubScreenState extends State<HubScreen> {
  static const _games = GameCatalog.games;

  final _pages = PageController();
  int _index = 0;

  /// The open tab: Games or Party Room.
  HubTab _tab = HubTab.games;

  void _openTab(HubTab tab) {
    if (tab == _tab) return;
    playSoundFrom(context, GameSound.tap);
    setState(() => _tab = tab);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  GameInfo get _game => _games[_index];

  void _play(GameInfo game) {
    final route = game.route;
    if (route != null) context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    // Back from Party Room returns to Games before leaving the app.
    return PopScope(
      canPop: _tab == HubTab.games,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = HubTab.games);
      },
      child: GameFrame(
        bottomBar: HubTabBar(tab: _tab, onSelected: _openTab),
        child: IndexedStack(
          index: _tab.index,
          children: [_gamesTab(), const PartyRoomTab()],
        ),
      ),
    );
  }

  Widget _gamesTab() {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Cards are 3:4 and as big as the screen allows, but shrink on
        // short screens so the Play button stays in view, never below a
        // readable size.
        final fullHeight =
            (constraints.maxWidth - AppSpacing.md * 2) * 4 / 3 +
            _GameCard.shadowRoom * 2;
        final tallest = math.max(200.0, constraints.maxHeight * 0.56);
        final shelfHeight = math.min(fullHeight, tallest);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - AppSpacing.md * 2,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Entrance(child: _Header(onSettings: _openSettings)),
                const SizedBox(height: AppSpacing.xxs),
                Entrance(
                  index: 1,
                  fromScale: 0.92,
                  child: SizedBox(
                    height: shelfHeight,
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: _games.length,
                      onPageChanged: (index) {
                        // A flick for every game that slides in.
                        playSoundFrom(context, GameSound.swipe);
                        setState(() => _index = index);
                      },
                      // Each card repaints alone while the cards slide.
                      itemBuilder: (context, index) => RepaintBoundary(
                        child: _GameCard(
                          game: _games[index],
                          onTap: () => _play(_games[index]),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Entrance(
                  index: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: _GameDetails(
                      game: _game,
                      games: _games,
                      dots: _Dots(count: _games.length, index: _index),
                      onPlay: () => _play(_game),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openSettings() {
    playSoundFrom(context, GameSound.tap);
    context.push(AppRoutes.settings);
  }
}

/// The pals, the app's name and tagline, and the settings button.
class _Header extends StatelessWidget {
  const _Header({required this.onSettings});

  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: [
          Image.asset(AppAssets.pals, height: 44, excludeFromSemantics: true),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Title3D(
                    AppStrings.appName,
                    style: AppText.title,
                    outlineWidth: 2.5,
                  ),
                ),
                Text(AppStrings.tagline, style: AppText.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            elevation: 1,
            child: IconButton(
              tooltip: 'Settings',
              iconSize: 28,
              constraints: const BoxConstraints(
                minWidth: AppSizes.minTapTarget,
                minHeight: AppSizes.minTapTarget,
              ),
              color: AppColors.navy,
              onPressed: onSettings,
              icon: const Icon(Icons.settings_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

/// One game's picture, filling the width. Swiping slides the next one in.
class _GameCard extends StatelessWidget {
  const _GameCard({required this.game, required this.onTap});

  /// Room above and below the card for its shadow. The swipe area cuts off
  /// whatever pokes out of it, so without room above, the top of the
  /// shadow was cut in a straight line that showed while swiping.
  static const shadowRoom = AppSpacing.sm;

  final GameInfo game;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: game.isPlayable ? game.name : '${game.name}, coming soon',
      child: GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            shadowRoom,
            AppSpacing.md,
            shadowRoom,
          ),
          child: Center(
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // The border is drawn over the picture, so it shows.
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.navy.withValues(alpha: 0.18),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.navy, width: 2.5),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      // Decoded once at the card's real size, so nothing is
                      // stretched again on every frame while it slides,
                      // which made fine lines in the picture shimmer.
                      child: LayoutBuilder(
                        builder: (context, box) => Image.asset(
                          game.picture,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                          filterQuality: FilterQuality.medium,
                          cacheWidth:
                              (box.maxWidth *
                                      MediaQuery.devicePixelRatioOf(context))
                                  .round(),
                        ),
                      ),
                    ),
                  ),
                  if (!game.isPlayable)
                    const Positioned(
                      bottom: AppSpacing.sm,
                      left: 0,
                      right: 0,
                      child: Center(child: _SoonBadge()),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SoonBadge extends StatelessWidget {
  const _SoonBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: AppColors.sunshine,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: AppColors.navy, width: 2),
      ),
      child: Text(
        'Coming soon',
        style: AppText.bodySmall,
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

/// A row of dots, with the current game's dot stretched wide.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: 'Game ${index + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var dot = 0; dot < count; dot++)
            AnimatedContainer(
              duration: reduceMotion ? Duration.zero : AppDurations.medium,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: dot == index ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: dot == index ? AppColors.navy : AppColors.navySoft,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
        ],
      ),
    );
  }
}

/// The chosen game's name, what it's like and how to start it.
///
/// Each part keeps the height of the tallest any game needs, so the Play
/// button (and everything above it) stays put while swiping, whether a
/// game's words take one line or two.
class _GameDetails extends StatelessWidget {
  const _GameDetails({
    required this.game,
    required this.games,
    required this.dots,
    required this.onPlay,
  });

  final GameInfo game;
  final List<GameInfo> games;
  final Widget dots;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final titleHeight = _tallest(context, ['Ag'], AppText.title, width);
        final taglineHeight = _tallest(
          context,
          games.map((g) => g.tagline),
          AppText.body,
          width,
        );
        final devicesHeight = math.max(
          _deviceIconSize,
          _tallest(
            context,
            GameDevices.values.map((d) => d.label),
            AppText.bodySmall,
            width - _deviceIconSize - AppSpacing.xxs,
          ),
        );
        return _build(
          reduceMotion: reduceMotion,
          titleHeight: titleHeight,
          taglineHeight: taglineHeight,
          devicesHeight: devicesHeight,
        );
      },
    );
  }

  static const _deviceIconSize = 22.0;

  /// The height of the tallest of [texts], laid out [width] wide.
  static double _tallest(
    BuildContext context,
    Iterable<String> texts,
    TextStyle style,
    double width,
  ) {
    var tallest = 0.0;
    for (final text in texts) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textAlign: TextAlign.center,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: math.max(0, width));
      tallest = math.max(tallest, painter.height);
      painter.dispose();
    }
    return tallest;
  }

  Widget _build({
    required bool reduceMotion,
    required double titleHeight,
    required double taglineHeight,
    required double devicesHeight,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: reduceMotion ? Duration.zero : AppDurations.medium,
          child: Column(
            key: ValueKey(game.id),
            children: [
              SizedBox(
                height: titleHeight,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    // Plain bold navy: the picture above is colourful
                    // enough, and the rainbow letters stay for the logo.
                    child: Text(
                      game.name,
                      textAlign: TextAlign.center,
                      style: AppText.title,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              SizedBox(
                height: taglineHeight,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Text(
                    game.tagline,
                    textAlign: TextAlign.center,
                    style: AppText.body,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              SizedBox(
                height: devicesHeight,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      game.devices == GameDevices.onePhone
                          ? Icons.smartphone_rounded
                          : Icons.groups_rounded,
                      color: AppColors.navy,
                      size: _deviceIconSize,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Flexible(
                      child: Text(game.devices.label, style: AppText.bodySmall),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        dots,
        const SizedBox(height: AppSpacing.md),
        GameButton(
          label: game.isPlayable ? 'Play' : 'Coming soon',
          icon: game.isPlayable
              ? Icons.play_arrow_rounded
              : Icons.hourglass_top_rounded,
          onPressed: game.isPlayable ? onPlay : null,
        ),
      ],
    );
  }
}
