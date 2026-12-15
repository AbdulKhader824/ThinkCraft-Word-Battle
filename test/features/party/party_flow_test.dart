import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/app.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/core/widgets/game_button.dart';
import 'package:thinkcraft_word_battle/features/party/party_lobby_screen.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/online/online_rooms.dart';
import 'package:thinkcraft_word_battle/services/party/app_party_service.dart';
import 'package:thinkcraft_word_battle/services/party/party_client.dart';
import 'package:thinkcraft_word_battle/services/party/party_engine.dart';
import 'package:thinkcraft_word_battle/services/rules/party_games.dart';
import 'package:thinkcraft_word_battle/models/player_profile.dart';

import '../../fakes.dart';
import '../../helpers.dart';
import '../../memory_relay.dart';

/// One pretend Wi-Fi network and relay. [service] is the phone under
/// test; [friendPhone] makes other phones.
class _World {
  _World() {
    service = phone(seed: 1);
  }

  final server = MemoryServer();
  final finder = FakeRoomFinder();
  final beacon = FakeRoomBeacon();
  final relay = MemoryRelay();
  late final AppPartyService service;

  AppPartyService phone({required int seed}) => AppPartyService(
    engine: PartyEngine(random: Random(seed)),
    finder: finder,
    beacon: beacon,
    startServer: () async => server,
    connect: server.connect,
    findAddress: () async => '192.168.1.5',
    online: OnlineRooms(
      openSocket: relay.open,
      relay: Uri.parse('wss://relay.example'),
      random: Random(seed),
    ),
    nearbyWait: const Duration(milliseconds: 50),
  );

  /// A friend's phone joins the room this phone hosts nearby.
  Future<PartyClient> friendJoins(WidgetTester tester, String name) async {
    final friend = PartyClient(connect: server.connect);
    await tester.runAsync(
      () => friend.join(
        address: 'host',
        port: nearbyGamePort,
        roomCode: service.room!.code,
        playerName: name,
        avatarIndex: 3,
      ),
    );
    await _waitFor(
      tester,
      () => service.room!.players.any((player) => player.name == name),
    );
    return friend;
  }
}

/// Lets real (in-memory) network messages arrive until [done].
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  for (var tries = 0; tries < 50 && !done(); tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps [finder] and lets the network work while the tap's future runs.
Future<void> _tapAndWait(
  WidgetTester tester,
  Finder finder,
  bool Function() done,
) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    await tester.tap(finder);
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await _waitFor(tester, done);
  await tester.pumpAndSettle();
}

Future<void> _createRoom(WidgetTester tester, {bool online = false}) async {
  await tapAndSettle(tester, buttonLabelled('Create Room'));
  expect(currentRoute(tester), AppRoutes.partyCreate);
  expect(find.byKey(const ValueKey('mode-practice')), findsNothing);
  await tester.enterText(find.byType(TextFormField).first, 'Sam');
  if (online) {
    await tapAndSettle(tester, find.byKey(const ValueKey('mode-online')));
  }
  await _tapAndWait(
    tester,
    buttonLabelled('Create Room'),
    () => currentRoute(tester) == AppRoutes.partyLobby,
  );
}

void main() {
  _layoutTests();

  testWidgets('the host opens a room, sees friends arrive, and leaving '
      'closes it', (tester) async {
    final world = _World();
    final shared = <String>[];
    await pumpGame(tester, party: world.service, shared: shared);
    await goToHome(tester);
    await _createRoom(tester);

    final code = world.service.room!.code;
    expect(find.text(code), findsOneWidget);
    expect(find.text('1 of 4 players'), findsOneWidget);
    expect(find.text('Waiting for friends to join...'), findsOneWidget);
    expect(find.textContaining('Host address: 192.168.1.5'), findsOneWidget);

    // The code works nearby as well as online, so it can always be shared.
    await tapAndSettle(tester, buttonLabelled('Share code'));
    expect(shared.single, contains(code));

    final riya = await world.friendJoins(tester, 'Riya');
    await tester.pumpAndSettle();
    expect(find.text('2 of 4 players'), findsOneWidget);
    expect(find.text('Riya'), findsOneWidget);
    expect(find.text('Pick a game to play together.'), findsOneWidget);
    expect(riya.room!.players, hasLength(2));

    // Back asks first, then closes the room for everyone.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave the Party Room?'), findsOneWidget);
    await _tapAndWait(
      tester,
      buttonLabelled('Leave Room'),
      () => riya.room == null,
    );
    expect(currentRoute(tester), AppRoutes.home);
    expect(world.service.room, isNull);
    expect(riya.room, isNull);
  });

  testWidgets('an online room says so', (tester) async {
    final world = _World();
    await pumpGame(tester, party: world.service);
    await goToHome(tester);
    await _createRoom(tester, online: true);

    expect(world.service.isOnline, isTrue);
    expect(find.text('Online room: friends anywhere'), findsOneWidget);
    expect(find.textContaining('Host address'), findsNothing);
  });

  testWidgets('a friend joins from the hub with only the code', (tester) async {
    final world = _World();
    final host = world.phone(seed: 7);
    await tester.runAsync(
      () => host.createRoom(
        playerName: 'Sam',
        avatarIndex: 1,
        capacity: 4,
        online: true,
      ),
    );
    final code = host.room!.code;

    await pumpGame(
      tester,
      party: world.service,
      profiles: MemoryProfileStore(const PlayerProfile(name: 'Riya')),
    );
    await goToHome(tester);
    await tester.enterText(find.byKey(const ValueKey('party-code')), code);
    await _tapAndWait(
      tester,
      buttonLabelled('Join'),
      () => currentRoute(tester) == AppRoutes.partyLobby,
    );

    expect(find.text(code), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Sam picks a game.'), findsOneWidget);
    expect(buttonLabelled('Pick a Game'), findsNothing);
    expect(host.room!.players.map((p) => p.name), ['Sam', 'Riya']);

    // The host closing the room sends the friend home.
    await tester.runAsync(host.leaveRoom);
    await _waitFor(tester, () => currentRoute(tester) == AppRoutes.home);
    expect(currentRoute(tester), AppRoutes.home);
    host.dispose();
  });

  testWidgets('joining without a saved name asks for one', (tester) async {
    final world = _World();
    final host = world.phone(seed: 7);
    await tester.runAsync(
      () => host.createRoom(
        playerName: 'Sam',
        avatarIndex: 1,
        capacity: 4,
        online: true,
      ),
    );
    final profiles = MemoryProfileStore();

    await pumpGame(tester, party: world.service, profiles: profiles);
    await goToHome(tester);
    await tester.enterText(
      find.byKey(const ValueKey('party-code')),
      host.room!.code,
    );
    await tapAndSettle(tester, buttonLabelled('Join'));
    expect(find.text("What's your name?"), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('name-dialog')), 'Kai');
    await _tapAndWait(
      tester,
      buttonLabelled('Join').last,
      () => currentRoute(tester) == AppRoutes.partyLobby,
    );
    expect(profiles.saved.name, 'Kai');
    expect(host.room!.players.map((p) => p.name), ['Sam', 'Kai']);
    await tester.runAsync(host.leaveRoom);
    await _waitFor(tester, () => currentRoute(tester) == AppRoutes.home);
    host.dispose();
  });

  testWidgets('a code with no room says why', (tester) async {
    final world = _World();
    await pumpGame(
      tester,
      party: world.service,
      profiles: MemoryProfileStore(const PlayerProfile(name: 'Riya')),
    );
    await goToHome(tester);
    await tester.enterText(find.byKey(const ValueKey('party-code')), 'XYZ789');
    await _tapAndWait(
      tester,
      buttonLabelled('Join'),
      () => find.text("Couldn't join").evaluate().isNotEmpty,
    );
    expect(find.text("Couldn't join"), findsOneWidget);
    expect(find.textContaining('no room with that code'), findsOneWidget);
    expect(currentRoute(tester), AppRoutes.home);
  });

  testWidgets('the host picks a game and its settings, and starts once '
      'friends are ready', (tester) async {
    final world = _World();
    await pumpGame(tester, party: world.service);
    await goToHome(tester);
    await _createRoom(tester);
    final riya = await world.friendJoins(tester, 'Riya');
    await tester.pumpAndSettle();

    await tapAndSettle(tester, buttonLabelled('Pick a Game'));
    expect(currentRoute(tester), AppRoutes.partyPick);
    await _waitFor(tester, () => riya.room!.picking);
    expect(riya.room!.picking, isTrue);

    // Two players: games that need three are greyed out and can't be
    // chosen.
    final impostor = find.byKey(const ValueKey('game-the_impostor'));
    await tester.scrollUntilVisible(impostor, 200);
    await tester.pumpAndSettle();
    expect(find.text('Needs 3 players'), findsNWidgets(2));
    await tester.tap(impostor, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(currentRoute(tester), AppRoutes.partyPick);

    final bomb = find.byKey(const ValueKey('game-pass_the_bomb'));
    await tester.scrollUntilVisible(bomb, 200);
    await tapAndSettle(tester, bomb);
    expect(
      currentRoute(tester),
      AppRoutes.partySettingsFor(PartyGames.passTheBomb),
    );
    await tapAndSettle(tester, find.byKey(const ValueKey('lives-3')));
    await tester.ensureVisible(find.byKey(const ValueKey('level-hard')));
    await tapAndSettle(tester, find.byKey(const ValueKey('level-hard')));
    await _tapAndWait(
      tester,
      buttonLabelled('Play This Game'),
      () => riya.room!.game != null,
    );

    expect(currentRoute(tester), AppRoutes.partyLobby);
    expect(riya.room!.picking, isFalse);
    expect(riya.room!.game, PartyGames.passTheBomb);
    expect(find.text('Pass the Bomb'), findsOneWidget);
    expect(find.text('3 lives each · Hard puzzles'), findsOneWidget);
    expect(find.text('Waiting for Riya to get ready...'), findsOneWidget);
    expect(_enabled(tester, 'party-start'), isFalse);

    await tester.runAsync(() => riya.setReady(true));
    await _waitFor(
      tester,
      () => find.text('Everyone is ready!').evaluate().isNotEmpty,
    );
    expect(_enabled(tester, 'party-start'), isTrue);
    await tapAndSettle(tester, find.byKey(const ValueKey('party-start')));
    expect(find.text(PartyLobbyScreen.startSoon), findsOneWidget);
  });

  testWidgets('a friend sees the host picking, then gets ready', (
    tester,
  ) async {
    final world = _World();
    final host = world.phone(seed: 7);
    await tester.runAsync(
      () => host.createRoom(
        playerName: 'Sam',
        avatarIndex: 1,
        capacity: 4,
        online: true,
      ),
    );
    await pumpGame(
      tester,
      party: world.service,
      profiles: MemoryProfileStore(const PlayerProfile(name: 'Riya')),
    );
    await goToHome(tester);
    await tester.enterText(
      find.byKey(const ValueKey('party-code')),
      host.room!.code,
    );
    await _tapAndWait(
      tester,
      buttonLabelled('Join'),
      () => currentRoute(tester) == AppRoutes.partyLobby,
    );

    await tester.runAsync(() => host.setPicking(true));
    await _waitFor(
      tester,
      () => find.text('Sam is picking a game...').evaluate().isNotEmpty,
    );
    expect(find.text('Sam is picking a game...'), findsOneWidget);

    await tester.runAsync(
      () => host.pickGame(
        PartyGames.guessTheDrawing,
        PartyGames.defaults(PartyGames.guessTheDrawing),
      ),
    );
    await _waitFor(
      tester,
      () => find.text('Guess the Drawing').evaluate().isNotEmpty,
    );
    expect(find.text('Guess the Drawing'), findsOneWidget);
    expect(find.text('Change'), findsNothing);
    expect(find.text('Tap Ready when you are.'), findsOneWidget);

    final me = world.service.localPlayerId!;
    await _tapAndWait(
      tester,
      buttonLabelled("I'm Ready"),
      () => host.room!.playerOrNull(me)!.isReady,
    );
    expect(host.room!.playerOrNull(me)!.isReady, isTrue);
    expect(buttonLabelled('Not Ready'), findsOneWidget);
    expect(find.text('Waiting for Sam to start...'), findsOneWidget);

    await tester.runAsync(host.leaveRoom);
    await _waitFor(tester, () => currentRoute(tester) == AppRoutes.home);
    host.dispose();
  });
}

void _layoutTests() {
  for (final (size, textScale) in [
    (const Size(360, 640), 1.6),
    (const Size(412, 915), 1.0),
  ]) {
    testWidgets('picking and every game\'s settings fit ($size, text '
        '$textScale)', (tester) async {
      final world = _World();
      await pumpGame(
        tester,
        party: world.service,
        size: size,
        textScale: textScale,
      );
      await goToHome(tester);
      await _createRoom(tester);
      await world.friendJoins(tester, 'Riya');
      await tester.pumpAndSettle();
      final router = ProviderScope.containerOf(
        tester.element(find.byType(ThinkCraftApp)),
      ).read(routerProvider);

      router.push(AppRoutes.partyPick);
      await tester.pumpAndSettle();
      expect(find.text('Pick a Game'), findsWidgets);
      for (final game in PartyGames.all) {
        router.push(AppRoutes.partySettingsFor(game));
        await tester.pumpAndSettle();
        expect(buttonLabelled('Play This Game'), findsOneWidget);
        router.pop();
        await tester.pumpAndSettle();
      }
      // Every game's card fits in the lobby too.
      for (final game in PartyGames.all) {
        await tester.runAsync(
          () => world.service.pickGame(game, PartyGames.defaults(game)),
        );
        await _waitFor(tester, () => world.service.room!.game == game);
        router.go(AppRoutes.partyLobby);
        await tester.pumpAndSettle();
        expect(find.byType(PickedGameCard), findsOneWidget);
      }
    });
  }
}

bool _enabled(WidgetTester tester, String key) =>
    tester.widget<GameButton>(find.byKey(ValueKey(key))).onPressed != null;
