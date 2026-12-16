// Renders the Play Store phone screenshots (1080 x 1920) from the real
// screens, without an emulator:
//
//   flutter test tool/store_screenshots_test.dart
//
// They're written to docs/store/, with the 512 x 512 icon and the 1024 x 500
// feature graphic. It lives in tool/, so normal
// `flutter test` runs never execute it.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/app.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/core/theme/app_text.dart';
import 'package:thinkcraft_word_battle/core/widgets/game_screen.dart';
import 'package:thinkcraft_word_battle/core/widgets/title_3d.dart';
import 'package:thinkcraft_word_battle/services/nearby/nearby_link.dart';
import 'package:thinkcraft_word_battle/services/online/online_rooms.dart';
import 'package:thinkcraft_word_battle/services/party/app_party_service.dart';
import 'package:thinkcraft_word_battle/services/party/party_client.dart';
import 'package:thinkcraft_word_battle/services/party/party_engine.dart';
import 'package:thinkcraft_word_battle/services/rules/game_rules.dart';
import 'package:thinkcraft_word_battle/services/rules/party_games.dart';

import '../test/fakes.dart';
import '../test/helpers.dart';
import '../test/memory_relay.dart';
import 'icon_background.dart';

const _out = 'docs/store';

/// Tests have no emoji font, so borrow Windows' one, under the family name
/// the app falls back to. (The test renderer can't draw today's Noto Color
/// Emoji, whose colour glyphs are a newer format.)
const _emojiFont = r'C:\Windows\Fonts\seguiemj.ttf';

/// A typical phone: 1080 x 1920 pixels at 2.625 pixels per dp.
Future<void> _phone(WidgetTester tester) async {
  tester.view.devicePixelRatio = 2.625;
  tester.view.physicalSize = const Size(1080, 1920);
  await tester.pump();
}

/// Test images load in the background, so wait for them for real.
Future<void> _loadImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _shoot(WidgetTester tester, String name, {Finder? root}) async {
  await _loadImages(tester);
  var box = tester.renderObject(root ?? find.byType(ThinkCraftApp));
  while (box.parent != null) {
    box = box.parent!;
  }
  final layer = box.debugLayer! as OffsetLayer;
  await tester.runAsync(() async {
    // The root layer already scales by the pixel ratio.
    final image = await layer.toImage(box.paintBounds);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _addPlayer(WidgetTester tester, String name) async {
  await tester.enterText(find.byType(TextFormField).first, name);
  await tapAndSettle(tester, find.byKey(const ValueKey('add-player')));
}

void main() {
  setUpAll(() async {
    final flutterRoot = File(Platform.resolvedExecutable)
        .parent
        .parent
        .parent
        .parent
        .parent
        .parent
        .path;
    for (final (family, path) in [
      ('Fredoka', 'assets/fonts/Fredoka.ttf'),
      ('Nunito', 'assets/fonts/Nunito.ttf'),
      ('Noto Color Emoji', _emojiFont),
      (
        'MaterialIcons',
        '$flutterRoot/bin/cache/artifacts/material_fonts/'
            'materialicons-regular.otf',
      ),
    ]) {
      final bytes = File(path).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  test('store icon, 512 x 512', () async {
    final svg = File('assets/images/logo.svg').readAsStringSync();
    final logo = await vg.loadPicture(SvgStringLoader(svg), null);
    const size = 512.0;
    const logoWidth = 400.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    paintIconBackground(canvas, size);
    final scale = logoWidth / logo.size.width;
    final logoHeight = logo.size.height * scale;
    canvas
      ..translate((size - logoWidth) / 2, (size - logoHeight) / 2)
      ..scale(scale)
      ..drawPicture(logo.picture);
    final image = await recorder.endRecording().toImage(512, 512);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/icon_512.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });

  testWidgets('feature graphic, 1024 x 500', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1024, 500);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(1024, 500),
            disableAnimations: true,
          ),
          child: GameBackground(
            child: Material(
              type: MaterialType.transparency,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SvgPicture.asset('assets/images/logo.svg', width: 300),
                  const SizedBox(width: 40),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Title3D(
                        'PlayPals',
                        style: AppText.display.copyWith(fontSize: 120),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Play together. Anywhere.',
                        style: AppText.heading.copyWith(fontSize: 38),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '7 party games for friends and family',
                        style: AppText.body.copyWith(fontSize: 26),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await _shoot(tester, 'feature_graphic', root: find.byType(MaterialApp));
  });

  testWidgets('1 hub', (tester) async {
    await pumpGame(tester);
    await _phone(tester);
    await goToHome(tester);
    await _shoot(tester, '1_hub');
  });

  testWidgets('2 party room and 3 pick a game', (tester) async {
    final server = MemoryServer();
    final relay = MemoryRelay();
    final party = AppPartyService(
      engine: PartyEngine(random: Random(7)),
      finder: FakeRoomFinder(),
      beacon: FakeRoomBeacon(),
      startServer: () async => server,
      connect: server.connect,
      findAddress: () async => '192.168.1.5',
      online: OnlineRooms(
        openSocket: relay.open,
        relay: Uri.parse('wss://relay.example'),
        random: Random(7),
      ),
    );
    await pumpGame(tester, party: party);
    await _phone(tester);
    await goToHome(tester);
    await tester.runAsync(
      () => party.createRoom(
        playerName: 'Sam',
        avatarIndex: 1,
        capacity: 6,
        online: true,
      ),
    );
    final friends = <PartyClient>[];
    for (final (name, avatar) in [('Riya', 4), ('Ali', 2), ('Mia', 6)]) {
      final friend = PartyClient(
        connect: party.online!.guest(code: party.room!.code, game: 'party'),
      );
      await tester.runAsync(
        () => friend.join(
          address: '',
          port: nearbyGamePort,
          roomCode: party.room!.code,
          playerName: name,
          avatarIndex: avatar,
        ),
      );
      friends.add(friend);
    }
    await tester.runAsync(
      () => party.pickGame(
        PartyGames.passTheBomb,
        PartyGames.defaults(PartyGames.passTheBomb),
      ),
    );
    for (final friend in friends) {
      await tester.runAsync(() async {
        await friend.setReady(true);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
    }
    await tester.pumpAndSettle();
    // Down to the faces and the picked game.
    // All the way down, then back a little so the top edge falls in the
    // gap above the code card's words.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 22));
    await tester.pumpAndSettle();
    await _shoot(tester, '2_party_room');

    await openRoute(tester, AppRoutes.partyPick);
    await _shoot(tester, '3_pick_a_game');
    for (final friend in friends) {
      friend.dispose();
    }
    await tester.runAsync(party.leaveRoom);
    await tester.pumpAndSettle();
  });

  testWidgets('4 word battle', (tester) async {
    final service = FakeGameService(
      fakeAnsweringRoom(deadline: clock.now().add(GameRules.answerTime)),
    );
    await pumpGame(tester, service: service);
    await _phone(tester);
    await pumpFrames(tester);
    await tester.enterText(find.byType(TextFormField).first, 'Monkey');
    FocusManager.instance.primaryFocus?.unfocus();
    await pumpFrames(tester);
    await tester.pump(const Duration(seconds: 20));
    await _shoot(tester, '4_word_battle');
  });

  testWidgets('5 truth or dare', (tester) async {
    await pumpGame(tester);
    await _phone(tester);
    await goToHome(tester);
    await openRoute(tester, AppRoutes.truthOrDare);
    await tapAndSettle(tester, buttonLabelled('Play'));
    for (final name in ['Riya', 'Ali', 'Mia']) {
      await _addPlayer(tester, name);
    }
    await tapAndSettle(tester, buttonLabelled('Start'));
    await tapAndSettle(tester, buttonLabelled('Dare'));
    await _shoot(tester, '5_truth_or_dare');
  });

  testWidgets('6 dumb charades', (tester) async {
    await pumpGame(tester);
    await _phone(tester);
    await goToHome(tester);
    await openRoute(tester, AppRoutes.charades);
    await tapAndSettle(tester, buttonLabelled('Play'));
    for (final name in ['Riya', 'Ali', 'Mia', 'Arun', 'Zara']) {
      await _addPlayer(tester, name);
    }
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _shoot(tester, '6_dumb_charades_teams');
    await tapAndSettle(tester, buttonLabelled('Start'));
    await tapAndSettle(tester, find.textContaining(': show me'));
    await _shoot(tester, '7_dumb_charades_movie');
  });
}
