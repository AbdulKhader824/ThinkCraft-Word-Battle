import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/party_room.dart';
import '../game_providers.dart';
import '../nearby/nearby_platform.dart';
import '../drawing/drawing_providers.dart';
import '../impostor/impostor_providers.dart';
import '../most_likely/most_likely_providers.dart';
import '../pass_the_bomb/bomb_providers.dart';
import '../rules/party_games.dart';
import 'app_party_service.dart';
import 'party_engine.dart';
import 'party_game.dart';
import 'party_service.dart';

/// The Party Room service for the whole app. Tests replace it with one
/// joined to a fake network.
final partyServiceProvider = Provider<PartyService>((ref) {
  final service = AppPartyService(
    engine: PartyEngine(),
    finder: ref.watch(roomFinderProvider),
    beacon: createRoomBeacon(),
    startServer: startNearbyServer,
    connect: connectNearby,
    findAddress: localNetworkAddress,
    online: ref.watch(onlineRoomsProvider),
    onNotice: ref.read(roomNoticeProvider.notifier).show,
    games: {
      if (ref.watch(gameServiceProvider) case final PartyGame wordBattle)
        PartyGames.wordBattle: wordBattle,
      if (ref.watch(bombServiceProvider) case final PartyGame bomb)
        PartyGames.passTheBomb: bomb,
      if (ref.watch(mostLikelyServiceProvider) case final PartyGame likely)
        PartyGames.mostLikelyTo: likely,
      if (ref.watch(impostorServiceProvider) case final PartyGame impostor)
        PartyGames.theImpostor: impostor,
      if (ref.watch(drawingServiceProvider) case final PartyGame drawing)
        PartyGames.guessTheDrawing: drawing,
    },
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Keeps the latest Party Room as Riverpod state, so widgets using
/// `ref.watch` rebuild whenever it changes.
class PartyRoomNotifier extends Notifier<PartyRoom?> {
  @override
  PartyRoom? build() {
    final service = ref.watch(partyServiceProvider);
    final subscription = service.roomChanges.listen((room) => state = room);
    ref.onDispose(subscription.cancel);
    return service.room;
  }
}

final partyRoomProvider = NotifierProvider<PartyRoomNotifier, PartyRoom?>(
  PartyRoomNotifier.new,
);
