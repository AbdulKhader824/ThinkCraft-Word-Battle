import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/bomb_room.dart';
import '../game_providers.dart';
import '../nearby/nearby_platform.dart';
import 'app_bomb_service.dart';
import 'bomb_engine.dart';
import 'bomb_service.dart';

/// The Pass the Bomb service for the whole app. Tests replace it with one
/// joined to a fake network.
final bombServiceProvider = Provider<BombService>((ref) {
  final service = AppBombService(
    engine: BombEngine(),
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

/// Keeps the latest Pass the Bomb room as Riverpod state, so widgets using
/// `ref.watch` rebuild whenever the game changes.
class BombRoomNotifier extends Notifier<BombRoom?> {
  @override
  BombRoom? build() {
    final service = ref.watch(bombServiceProvider);
    final subscription = service.roomChanges.listen((room) => state = room);
    ref.onDispose(subscription.cancel);
    return service.room;
  }
}

final bombRoomProvider = NotifierProvider<BombRoomNotifier, BombRoom?>(
  BombRoomNotifier.new,
);
