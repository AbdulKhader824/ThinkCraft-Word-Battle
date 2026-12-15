import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/party_room.dart';
import '../game_providers.dart';
import '../nearby/nearby_platform.dart';
import 'app_party_service.dart';
import 'party_engine.dart';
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
