import 'dart:async';

import '../../models/impostor_room.dart';
import '../game_service.dart';
import '../nearby/nearby_discovery.dart';
import '../nearby/nearby_link.dart';
import '../online/online_rooms.dart';
import '../online/relay.dart';
import '../party/party_game.dart';
import '../rules/party_games.dart';
import 'impostor_client.dart';
import 'impostor_engine.dart';
import 'impostor_host.dart';
import 'impostor_service.dart';

/// The Impostor service the app uses. A room this phone hosts runs in
/// [engine], with an [ImpostorHost] so friends' phones can play, and is
/// announced with a [RoomBeacon] while in the lobby. Joining a friend's
/// room uses an [ImpostorClient].
class AppImpostorService implements ImpostorService, PartyGame {
  AppImpostorService({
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
      if (_hosting) _publish(room);
    });
  }

  final ImpostorEngine engine;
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

  final _changes = StreamController<ImpostorRoom?>.broadcast();
  late final StreamSubscription<ImpostorRoom?> _engineRoom;
  StreamSubscription<ImpostorRoom?>? _clientRoom;

  ImpostorHost? _host;
  ImpostorClient? _client;
  bool _announcing = false;
  String? _hostAddress;
  bool _isOnline = false;

  /// True while playing inside a Party Room, whose code and connection
  /// this game borrows, so it isn't announced on its own.
  bool _inParty = false;
  StreamSubscription<ImpostorRoom?>? _partyStart;
  Timer? _partyStartTimer;

  bool get _hosting => _host != null;

  @override
  ImpostorRoom? get room {
    if (_hosting) return engine.roomFor(ImpostorEngine.hostId);
    return _client?.room;
  }

  @override
  Stream<ImpostorRoom?> get roomChanges => _changes.stream;

  @override
  String? get localPlayerId {
    if (_hosting) return engine.room == null ? null : ImpostorEngine.hostId;
    return _client?.localPlayerId;
  }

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

  void _publish(ImpostorRoom? room) {
    if (!_changes.isClosed) _changes.add(room);
    unawaited(_announce(room));
    if (room == null) unawaited(_stop());
  }

  @override
  Future<void> createRoom({
    required String playerName,
    required int avatarIndex,
    required int capacity,
    required ImpostorSettings settings,
    bool online = false,
  }) async {
    await _leaveCurrent();
    if (online) {
      final server = await _online.host(game: NearbyRoomInfo.theImpostor);
      _host = ImpostorHost(engine: engine, server: server)..start();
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
    _host = ImpostorHost(engine: engine, server: server)..start();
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
          room.code == roomCode && room.game == NearbyRoomInfo.theImpostor,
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
        ? _online.guest(code: roomCode, game: NearbyRoomInfo.theImpostor)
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
    final client = ImpostorClient(connect: connect);
    _client = client;
    _isOnline = online;
    _clientRoom = client.roomChanges.listen((room) {
      if (identical(_client, client)) _publish(room);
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
  Future<void> _announce(ImpostorRoom? room) async {
    final wanted =
        _hosting &&
        !_isOnline &&
        !_inParty &&
        room != null &&
        room.phase == ImpostorPhase.lobby &&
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
        game: NearbyRoomInfo.theImpostor,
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
    _clientRoom = null;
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
    _host = ImpostorHost(engine: engine, server: server)..start();
    _isOnline = online;
    _inParty = true;
    engine.createRoom(
      hostName: hostName,
      avatarIndex: avatarIndex,
      capacity: capacity,
      settings: PartyGames.impostorSettings(settings),
      code: code,
    );
    _partyStart = engine.roomChanges.listen((_) => _startForParty(expected));
    _partyStartTimer = Timer(startWithin, () => _startForParty(0));
  }

  /// Starts the Party Room's game once [expected] players are here (0:
  /// now, with whoever came). Too few players closes it.
  void _startForParty(int expected) {
    final room = engine.room;
    if (room == null || room.phase != ImpostorPhase.lobby) return;
    if (room.players.length < expected) return;
    _partyStartTimer?.cancel();
    _partyStartTimer = null;
    unawaited(_partyStart?.cancel());
    _partyStart = null;
    for (final player in room.players) {
      if (!player.isHost) engine.setReady(player.id, true);
    }
    if (engine.room?.canStart ?? false) {
      engine.startGame(ImpostorEngine.hostId);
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
    if (_hosting) engine.startGame(ImpostorEngine.hostId);
  }

  @override
  Future<void> clueDone() async {
    if (_hosting) {
      engine.clueDone(ImpostorEngine.hostId);
    } else {
      await _client?.clueDone();
    }
  }

  @override
  Future<void> voteNow() async {
    if (_hosting) engine.voteNow(ImpostorEngine.hostId);
  }

  @override
  Future<void> vote(String suspectId) async {
    if (_hosting) {
      engine.vote(ImpostorEngine.hostId, suspectId);
    } else {
      await _client?.vote(suspectId);
    }
  }

  @override
  Future<void> guessWord(String word) async {
    if (_hosting) {
      engine.guessWord(ImpostorEngine.hostId, word);
    } else {
      await _client?.guessWord(word);
    }
  }

  @override
  Future<void> nextRound() async {
    if (_hosting) {
      engine.nextRound(ImpostorEngine.hostId);
    } else {
      await _client?.nextRound();
    }
  }

  @override
  Future<void> newGame() async {
    if (_hosting) engine.newGame(ImpostorEngine.hostId);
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
    engine.dispose();
    _changes.close();
  }
}
