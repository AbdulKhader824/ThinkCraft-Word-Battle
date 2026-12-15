import 'dart:async';

import '../../models/drawing_room.dart';
import '../../models/sketch.dart';
import '../game_service.dart';
import '../nearby/nearby_discovery.dart';
import '../nearby/nearby_link.dart';
import '../online/online_rooms.dart';
import '../online/relay.dart';
import '../party/party_game.dart';
import '../rules/party_games.dart';
import 'drawing_client.dart';
import 'drawing_engine.dart';
import 'drawing_host.dart';
import 'drawing_service.dart';

/// The Guess the Drawing service the app uses. A room this phone hosts
/// runs in [engine], with a [DrawingHost] so friends' phones can play, and
/// is announced with a [RoomBeacon] while in the lobby. Joining a friend's
/// room uses a [DrawingClient].
class AppDrawingService implements DrawingService, PartyGame {
  AppDrawingService({
    required this.engine,
    required this.finder,
    required this.beacon,
    required this.startServer,
    required this.connect,
    required this.findAddress,
    this.online,
    this.onNotice,
  }) {
    _engineRoom = engine.roomChanges.listen((_) {
      if (_hosting) {
        _publish(room);
        _sketchChanged();
      }
    });
    _engineInk = engine.inkChanges.listen((_) {
      if (_hosting) _sketchChanged();
    });
  }

  final DrawingEngine engine;
  final RoomFinder finder;
  final RoomBeacon beacon;
  final Future<NearbyServer> Function() startServer;
  final NearbyConnector connect;
  final Future<String?> Function() findAddress;

  /// Opens and joins online rooms through the relay. Null where they
  /// aren't offered.
  final OnlineRooms? online;

  /// Tells the player something happened outside the screens' control,
  /// such as an online room being lost.
  final void Function(String message)? onNotice;

  final _changes = StreamController<DrawingRoom?>.broadcast();
  final _sketchChanges = StreamController<void>.broadcast();
  late final StreamSubscription<DrawingRoom?> _engineRoom;
  late final StreamSubscription<InkEvent> _engineInk;
  StreamSubscription<DrawingRoom?>? _clientRoom;
  StreamSubscription<void>? _clientSketch;

  DrawingHost? _host;
  DrawingClient? _client;
  bool _announcing = false;
  String? _hostAddress;
  bool _isOnline = false;

  /// True while playing inside a Party Room, whose code and connection
  /// this game borrows, so it isn't announced on its own.
  bool _inParty = false;
  StreamSubscription<DrawingRoom?>? _partyStart;
  Timer? _partyStartTimer;

  bool get _hosting => _host != null;

  @override
  DrawingRoom? get room {
    if (_hosting) return engine.roomFor(DrawingEngine.hostId);
    return _client?.room;
  }

  @override
  Stream<DrawingRoom?> get roomChanges => _changes.stream;

  @override
  String? get localPlayerId {
    if (_hosting) return engine.room == null ? null : DrawingEngine.hostId;
    return _client?.localPlayerId;
  }

  @override
  Sketch get sketch => _client?.sketch ?? engine.sketch;

  @override
  Stream<void> get sketchChanges => _sketchChanges.stream;

  @override
  String? get hostAddress => _hostAddress;

  @override
  bool get isOnline => _isOnline;

  OnlineRooms get _online {
    final online = this.online;
    if (online == null) {
      throw const JoinRefused('Online rooms need the phone app.');
    }
    return online;
  }

  void _publish(DrawingRoom? room) {
    if (!_changes.isClosed) _changes.add(room);
    unawaited(_announce(room));
    if (room == null) unawaited(_stop());
  }

  void _sketchChanged() {
    if (!_sketchChanges.isClosed) _sketchChanges.add(null);
  }

  @override
  Future<void> createRoom({
    required String playerName,
    required int avatarIndex,
    required int capacity,
    required DrawingSettings settings,
    bool online = false,
  }) async {
    await _leaveCurrent();
    if (online) {
      final server = await _online.host(game: NearbyRoomInfo.guessTheDrawing);
      _host = DrawingHost(engine: engine, server: server)..start();
      _isOnline = true;
      unawaited(server.lost.then((_) => _lost(server)));
      engine.createRoom(
        hostName: playerName,
        avatarIndex: avatarIndex,
        capacity: capacity,
        settings: settings,
        code: server.code,
      );
      return;
    }

    final NearbyServer server;
    try {
      server = await startServer();
    } on Object {
      throw const JoinRefused(
        "Couldn't open a room on this network. Check Wi-Fi or your hotspot.",
      );
    }
    _host = DrawingHost(engine: engine, server: server)..start();
    _hostAddress = await findAddress();
    engine.createRoom(
      hostName: playerName,
      avatarIndex: avatarIndex,
      capacity: capacity,
      settings: settings,
    );
  }

  /// The online room's connection is gone for good: the room closes.
  Future<void> _lost(RelayServer server) async {
    if (!identical(_host?.server, server)) return;
    onNotice?.call(onlineRoomLost);
    await leaveRoom();
  }

  @override
  Future<void> joinRoom({
    required String playerName,
    required String roomCode,
    int avatarIndex = 0,
    String? hostAddress,
    bool online = false,
  }) async {
    final found = finder.current.where(
      (room) =>
          room.code == roomCode && room.game == NearbyRoomInfo.guessTheDrawing,
    );
    final address = online ? '' : hostAddress ?? found.firstOrNull?.address;
    final port = hostAddress == null
        ? found.firstOrNull?.port ?? nearbyGamePort
        : nearbyGamePort;
    if (address == null) {
      throw JoinRefused(
        'No room $roomCode found nearby. Join the same Wi-Fi or hotspot as '
        'the host, then try again.',
      );
    }

    final link = online
        ? _online.guest(code: roomCode, game: NearbyRoomInfo.guessTheDrawing)
        : connect;

    await _leaveCurrent();
    await _join(
      connect: link,
      address: address,
      port: port,
      roomCode: roomCode,
      playerName: playerName,
      avatarIndex: avatarIndex,
      online: online,
    );
  }

  Future<void> _join({
    required NearbyConnector connect,
    required String address,
    required int port,
    required String roomCode,
    required String playerName,
    required int avatarIndex,
    required bool online,
  }) async {
    final client = DrawingClient(connect: connect);
    _client = client;
    _isOnline = online;
    _clientRoom = client.roomChanges.listen((room) {
      if (identical(_client, client)) _publish(room);
    });
    _clientSketch = client.sketchChanges.listen((_) {
      if (identical(_client, client)) _sketchChanged();
    });
    try {
      await client.join(
        address: address,
        port: port,
        roomCode: roomCode,
        playerName: playerName,
        avatarIndex: avatarIndex,
      );
    } on Object {
      _isOnline = false;
      await _dropClient();
      rethrow;
    }
  }

  /// Announces a hosted room while it waits in the lobby for friends.
  Future<void> _announce(DrawingRoom? room) async {
    final wanted =
        _hosting &&
        !_isOnline &&
        !_inParty &&
        room != null &&
        room.phase == DrawingPhase.lobby &&
        room.emptySeats > 0;
    if (wanted == _announcing) return;
    _announcing = wanted;
    if (!wanted) {
      await beacon.stop();
      return;
    }
    await beacon.start(() {
      final current = engine.room!;
      final host = current.host;
      return NearbyRoomInfo(
        code: current.code,
        hostName: host.name,
        hostAvatar: host.avatarIndex,
        playerCount: current.players.length,
        capacity: current.capacity,
        address: _hostAddress ?? '',
        port: _host?.server.port ?? nearbyGamePort,
        game: NearbyRoomInfo.guessTheDrawing,
      );
    });
  }

  Future<void> _leaveCurrent() async {
    if (_hosting && engine.room != null) {
      engine.close();
      _publish(null);
    }
    if (_client?.room != null) {
      await _client!.leaveRoom();
      _publish(null);
    }
    await _stop();
  }

  Future<void> _dropClient() async {
    final client = _client;
    _client = null;
    await _clientRoom?.cancel();
    await _clientSketch?.cancel();
    _clientRoom = null;
    _clientSketch = null;
    client?.dispose();
  }

  Future<void> _stop() async {
    _inParty = false;
    _partyStartTimer?.cancel();
    _partyStartTimer = null;
    unawaited(_partyStart?.cancel());
    _partyStart = null;
    final host = _host;
    _host = null;
    _hostAddress = null;
    _isOnline = false;
    if (_announcing) {
      _announcing = false;
      await beacon.stop();
    }
    await host?.stop();
    await _dropClient();
  }

  @override
  Future<void> hostInParty({
    required NearbyServer server,
    required String code,
    required String hostName,
    required int avatarIndex,
    required int capacity,
    required Map<String, Object?> settings,
    required int expected,
    required bool online,
    Duration startWithin = partyStartWithin,
  }) async {
    await _leaveCurrent();
    _host = DrawingHost(engine: engine, server: server)..start();
    _isOnline = online;
    _inParty = true;
    engine.createRoom(
      hostName: hostName,
      avatarIndex: avatarIndex,
      capacity: capacity,
      settings: PartyGames.drawingSettings(settings),
      code: code,
    );
    _partyStart = engine.roomChanges.listen((_) => _startForParty(expected));
    _partyStartTimer = Timer(startWithin, () => _startForParty(0));
  }

  /// Starts the Party Room's game once [expected] players are here (0:
  /// now, with whoever came). Too few players closes it.
  void _startForParty(int expected) {
    final room = engine.room;
    if (room == null || room.phase != DrawingPhase.lobby) return;
    if (room.players.length < expected) return;
    _partyStartTimer?.cancel();
    _partyStartTimer = null;
    unawaited(_partyStart?.cancel());
    _partyStart = null;
    for (final player in room.players) {
      if (!player.isHost) engine.setReady(player.id, true);
    }
    if (engine.room?.canStart ?? false) {
      engine.startGame(DrawingEngine.hostId);
    } else {
      unawaited(leaveRoom());
    }
  }

  @override
  Future<void> joinInParty({
    required NearbyConnector connect,
    required String code,
    required String playerName,
    required int avatarIndex,
    required bool online,
  }) async {
    await _leaveCurrent();
    _inParty = true;
    await _join(
      connect: connect,
      address: '',
      port: 0,
      roomCode: code,
      playerName: playerName,
      avatarIndex: avatarIndex,
      online: online,
    );
  }

  @override
  Future<void> setReady(bool isReady) async {
    if (_hosting) return;
    await _client?.setReady(isReady);
  }

  @override
  Future<void> startGame() async {
    if (_hosting) engine.startGame(DrawingEngine.hostId);
  }

  @override
  Future<void> chooseWord(int index) async {
    if (_hosting) {
      engine.chooseWord(DrawingEngine.hostId, index);
    } else {
      await _client?.chooseWord(index);
    }
  }

  @override
  void draw(SketchOp op) {
    if (_hosting) {
      final room = engine.room;
      if (room != null) engine.draw(DrawingEngine.hostId, room.turnId, op);
    } else {
      _client?.draw(op);
    }
  }

  @override
  Future<void> guess(String text) async {
    if (_hosting) {
      engine.guess(DrawingEngine.hostId, text);
    } else {
      await _client?.guess(text);
    }
  }

  @override
  Future<void> nextRound() async {
    if (_hosting) {
      engine.nextRound(DrawingEngine.hostId);
    } else {
      await _client?.nextRound();
    }
  }

  @override
  Future<void> newGame() async {
    if (_hosting) engine.newGame(DrawingEngine.hostId);
  }

  @override
  Future<void> refresh() async {
    if (_hosting) engine.refresh();
  }

  @override
  Future<void> leaveRoom() async {
    if (_hosting) {
      // The host leaving closes the room for everyone. The screens hear
      // now, rather than from the engine's later message, which arrives
      // after hosting has stopped and would be ignored.
      engine.close();
      _publish(null);
    } else {
      final client = _client;
      if (client != null) {
        await client.leaveRoom();
        _publish(null);
      }
    }
    await _stop();
  }

  @override
  void dispose() {
    unawaited(_stop());
    unawaited(_engineRoom.cancel());
    unawaited(_engineInk.cancel());
    engine.dispose();
    _changes.close();
    _sketchChanges.close();
  }
}
