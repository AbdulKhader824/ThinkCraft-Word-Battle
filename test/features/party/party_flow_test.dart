import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/features/party/party_lobby_screen.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/online/online_rooms.dart';
import 'package:thinkcraft_word_battle/services/party/app_party_service.dart';
import 'package:thinkcraft_word_battle/services/party/party_client.dart';
import 'package:thinkcraft_word_battle/services/party/party_engine.dart';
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
    expect(find.text(PartyLobbyScreen.pickSoon), findsOneWidget);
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
    expect(find.text('The host picks a game.'), findsOneWidget);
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
}
