import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/app/router.dart';
import 'package:thinkcraft_word_battle/models/player_profile.dart';
import 'package:thinkcraft_word_battle/services/music_service.dart';

import '../fakes.dart';
import '../helpers.dart';

void main() {
  test('every tune is bundled as a small OGG file', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final music in GameMusic.values) {
      final data = await rootBundle.load('assets/${music.asset}');
      final header = String.fromCharCodes(data.buffer.asUint8List(0, 4));
      expect(header, 'OggS', reason: music.asset);
      expect(data.lengthInBytes, lessThan(500 * 1024), reason: music.asset);
    }
  });

  test('each game has its own tune once it starts; menus share one', () {
    expect(musicForRoute(AppRoutes.home), GameMusic.menu);
    expect(musicForRoute(AppRoutes.settings), GameMusic.menu);
    expect(musicForRoute(AppRoutes.partyLobby), GameMusic.menu);
    expect(musicForRoute(AppRoutes.createRoom), GameMusic.menu);
    expect(musicForRoute(AppRoutes.truthOrDareSetup), GameMusic.menu);

    expect(musicForRoute(AppRoutes.lobby), GameMusic.wordBattle);
    expect(musicForRoute(AppRoutes.answering), GameMusic.wordBattle);
    expect(musicForRoute(AppRoutes.drawingPlay), GameMusic.guessTheDrawing);
    expect(musicForRoute(AppRoutes.impostorPlay), GameMusic.theImpostor);
    expect(musicForRoute(AppRoutes.mostLikelyResults), GameMusic.mostLikelyTo);
    expect(musicForRoute(AppRoutes.truthOrDarePlay), GameMusic.truthOrDare);
    expect(musicForRoute(AppRoutes.truthOrDareResults), GameMusic.truthOrDare);
    expect(musicForRoute(AppRoutes.bombPlay), GameMusic.passTheBomb);
    expect(musicForRoute(AppRoutes.bombHowToPlay), GameMusic.menu);
    expect(musicForRoute(AppRoutes.charadesPlay), GameMusic.dumbCharades);
    expect(musicForRoute(AppRoutes.charadesSetup), GameMusic.menu);
  });

  testWidgets('the menu tune plays, then the game\'s when it starts', (
    tester,
  ) async {
    final music = FakeMusicPlayer();
    await pumpGame(tester, music: music);
    await goToHome(tester);
    expect(music.playing, GameMusic.menu);

    await openRoute(tester, AppRoutes.truthOrDare);
    await tapAndSettle(tester, buttonLabelled('Play'));
    expect(music.playing, GameMusic.menu);
    for (final name in ['Sam', 'Riya']) {
      await tester.enterText(find.byType(TextFormField).first, name);
      await tapAndSettle(tester, find.byKey(const ValueKey('add-player')));
    }
    await tester.ensureVisible(buttonLabelled('Start'));
    await tapAndSettle(tester, buttonLabelled('Start'));

    expect(currentRoute(tester), AppRoutes.truthOrDarePlay);
    expect(music.playing, GameMusic.truthOrDare);
  });

  testWidgets('the Music switch stops and starts it straight away', (
    tester,
  ) async {
    final music = FakeMusicPlayer();
    final profiles = MemoryProfileStore();
    await pumpGame(tester, music: music, profiles: profiles);
    await goToHome(tester);
    await openRoute(tester, AppRoutes.settings);
    expect(music.playing, GameMusic.menu);

    final toggle = find.byKey(const ValueKey('music-switch'));
    await tester.ensureVisible(toggle);
    await tapAndSettle(tester, toggle);
    expect(music.playing, isNull);
    expect(profiles.saved.musicOn, isFalse);

    await tapAndSettle(tester, toggle);
    expect(music.playing, GameMusic.menu);
    expect(profiles.saved.musicOn, isTrue);
  });

  testWidgets('music off in the saved profile stays silent', (tester) async {
    final music = FakeMusicPlayer();
    await pumpGame(
      tester,
      music: music,
      profiles: MemoryProfileStore(const PlayerProfile(musicOn: false)),
    );
    await goToHome(tester);
    expect(music.playing, isNull);
  });

  testWidgets('music pauses while the app is in the background', (
    tester,
  ) async {
    final music = FakeMusicPlayer();
    await pumpGame(tester, music: music);
    await goToHome(tester);

    void become(AppLifecycleState state) =>
        tester.binding.handleAppLifecycleStateChanged(state);

    // A dialog over the app keeps it playing.
    become(AppLifecycleState.inactive);
    expect(music.paused, isFalse);
    become(AppLifecycleState.hidden);
    become(AppLifecycleState.paused);
    expect(music.paused, isTrue);

    become(AppLifecycleState.hidden);
    become(AppLifecycleState.inactive);
    become(AppLifecycleState.resumed);
    expect(music.paused, isFalse);
    expect(music.playing, GameMusic.menu);
  });
}
