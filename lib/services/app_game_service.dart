import 'dart:async';

import '../models/category.dart';
import '../models/game_phase.dart';
import '../models/game_settings.dart';
import '../models/room.dart';
import '../models/vote.dart';
import 'game_service.dart';
import 'local_game_service.dart';
import 'nearby/nearby_client.dart';
import 'nearby/nearby_discovery.dart';
import 'nearby/nearby_host.dart';
import 'nearby/nearby_link.dart';
import 'online/online_rooms.dart';
import 'online/relay.dart';
import 'party/party_game.dart';
import 'rules/party_games.dart';

/// The game service the app uses. It hands each game to the right place:
///
/// - **Practice** and rooms this phone **hosts** run in [engine], here on
///   the phone. A hosted room also opens a [NearbyHost], so friends' phones
///   can play in it, and announces itself with a [RoomBeacon].
/// - Joining a friend's room uses a [NearbyClientService], which talks to
///   the host's phone.
/// - **Online** rooms work the same way, but through the relay server
///   ([online]) instead of Wi-Fi, and aren't announced.
///
/// Screens only see [GameService], so none of this reaches them.
class AppGameService implements GameService, PartyGame {
  AppGameService({
    required this.engine,
    required this.finder,
    required this.beacon,
    required this.startServer,
    required this.connect,
    required this.findAddress,
    this.online,
    this.onNotice,
  }) {
    _engineChanges = engine.roomChanges.listen((room) {
      if (identical(_active, engine)) _onRoom(room);
    });
  }

  final LocalGameService engine;
  final RoomFinder finder;
  final RoomBeacon beacon;
  final Future<NearbyServer> Function() startServer;
  final NearbyConnector connect;
  final Future<String?> Function() findAddress;

  /// Opens and joins online rooms. Null where they aren't offered.
  final OnlineRooms? online;

  /// Tells the player something happened outside the screens' control,
  /// such as an online room being lost.
  final void Function(String message)? onNotice;

  final _changes = StreamController<Room?>.broadcast();
  late final StreamSubscription<Room?> _engineChanges;
  StreamSubscription<Room?>? _clientChanges;

  late GameService _active = engine;
  NearbyHost? _host;
  NearbyClientService? _client;
  bool _announcing = false;

  /// True while playing inside a Party Room, whose code and connection
  /// this game borrows, so it isn't announced on its own.
  bool _inParty = false;
  StreamSubscription<Room?>? _partyStart;
  Timer? _partyStartTimer;

  /// Where friends can reach a room this phone hosts, for typing in if
  /// it doesn't show up by itself. Null when not hosting.
  String? get hostAddress => _hostAddress;
  String? _hostAddress;

  @override
  Room? get room => _active.room;

  @override
  Stream<Room?> get roomChanges => _changes.stream;

  @override
  String? get localPlayerId => _active.localPlayerId;

  @override
  Future<void> createRoom({
    required String playerName,
    required int playerCount,
    int avatarIndex = 0,
    GameSettings? settings,
    RoomMode mode = RoomMode.practice,
    bool fillWithBots = false,
  }) async {
    await _stopNearby();
    _active = engine;

    String? code;
    if (mode == RoomMode.online) {
      final server = await _online.host(game: NearbyRoomInfo.wordBattle);
      code = server.code;
      _host = NearbyHost(engine: engine, server: server)..start();
      unawaited(server.lost.then((_) => _lost(server)));
    } else if (mode == RoomMode.nearby) {
      // Open the door for friends first, so a problem shows before the
      // lobby does.
      final NearbyServer server;
      try {
        server = await startServer();
      } on Object {
        throw const JoinRefused(
          "Couldn't open a room on this network. Check Wi-Fi or your hotspot.",
        );
      }
      _host = NearbyHost(engine: engine, server: server)..start();
      _hostAddress = await findAddress();
    }

    await engine.createRoom(
      playerName: playerName,
      playerCount: playerCount,
      avatarIndex: avatarIndex,
      settings: settings,
      mode: mode,
      fillWithBots: fillWithBots,
      code: code,
    );
  }

  OnlineRooms get _online {
    final online = this.online;
    if (online == null) {
      throw const JoinRefused('Online rooms need the phone app.');
    }
    return online;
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
    final found = finder.current.where((room) => room.code == roomCode);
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
        ? _online.guest(code: roomCode, game: NearbyRoomInfo.wordBattle)
        : connect;

    await _leaveCurrent();
    await _join(
      connect: link,
      address: address,
      port: port,
      roomCode: roomCode,
      playerName: playerName,
      avatarIndex: avatarIndex,
    );
  }

  Future<void> _join({
    required NearbyConnector connect,
    required String address,
    required int port,
    required String roomCode,
    required String playerName,
    required int avatarIndex,
  }) async {
    final client = NearbyClientService(connect: connect);
    // Switch over before joining, so the room the host sends straight after
    // its welcome isn't missed.
    _client = client;
    _active = client;
    _clientChanges = client.roomChanges.listen((room) {
      if (identical(_active, client)) _onRoom(room);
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
      await _clientChanges?.cancel();
      _clientChanges = null;
      _client = null;
      _active = engine;
      client.dispose();
      rethrow;
    }
  }

  /// Passes on each change, and tidies up when a room ends.
  void _onRoom(Room? room) {
    if (!_changes.isClosed) _changes.add(room);
    unawaited(_announce(room));
    if (room == null) unawaited(_stopNearby());
  }

  /// Announces a hosted room while it's waiting in the lobby for friends.
  Future<void> _announce(Room? room) async {
    final wanted =
        _host != null &&
        !_inParty &&
        room != null &&
        room.mode == RoomMode.nearby &&
        room.phase == GamePhase.lobby &&
        room.players.length < LocalGameService.maxPlayers;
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
      );
    });
  }

  Future<void> _leaveCurrent() async {
    if (_active.room != null) await _active.leaveRoom();
    await _stopNearby();
  }

  Future<void> _stopNearby() async {
    _inParty = false;
    _partyStartTimer?.cancel();
    _partyStartTimer = null;
    unawaited(_partyStart?.cancel());
    _partyStart = null;
    final host = _host;
    final client = _client;
    _host = null;
    _client = null;
    _hostAddress = null;
    if (_announcing) {
      _announcing = false;
      await beacon.stop();
    }
    await host?.stop();
    if (client != null) {
      await _clientChanges?.cancel();
      _clientChanges = null;
      client.dispose();
      if (identical(_active, client)) _active = engine;
    }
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
    _active = engine;
    _host = NearbyHost(engine: engine, server: server)..start();
    _inParty = true;
    await engine.createRoom(
      playerName: hostName,
      playerCount: capacity,
      avatarIndex: avatarIndex,
      settings: PartyGames.wordBattleSettings(settings),
      mode: online ? RoomMode.online : RoomMode.nearby,
      code: code,
    );
    _partyStart = engine.roomChanges.listen((_) => _startForParty(expected));
    _partyStartTimer = Timer(startWithin, () => _startForParty(0));
  }

  /// Starts the Party Room's game once [expected] players are here (0:
  /// now, with whoever came). Too few players closes it.
  void _startForParty(int expected) {
    final room = engine.room;
    if (room == null || room.phase != GamePhase.lobby) return;
    if (room.players.length < expected) return;
    _partyStartTimer?.cancel();
    _partyStartTimer = null;
    unawaited(_partyStart?.cancel());
    _partyStart = null;
    for (final player in room.players) {
      if (!player.isHost && !player.isReady) {
        engine.setReadyFor(player.id, true);
      }
    }
    if (engine.room?.canStart ?? false) {
      unawaited(engine.startRound());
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
    await _join(
      connect: connect,
      address: '',
      port: 0,
      roomCode: code,
      playerName: playerName,
      avatarIndex: avatarIndex,
    );
  }

  @override
  Future<void> setReady(bool isReady) => _active.setReady(isReady);

  @override
  Future<void> startRound() => _active.startRound();

  @override
  Future<void> selectLetter(String letter) => _active.selectLetter(letter);

  @override
  Future<void> updateAnswer(Category category, String text) {
    return _active.updateAnswer(category, text);
  }

  @override
  Future<void> submitAnswers() => _active.submitAnswers();

  @override
  Future<void> castVote(String ballotItemId, VoteChoice choice) {
    return _active.castVote(ballotItemId, choice);
  }

  @override
  Future<void> nextRound() => _active.nextRound();

  @override
  Future<void> newGame() => _active.newGame();

  @override
  Future<void> refresh() => _active.refresh();

  @override
  Future<void> leaveRoom() async {
    final active = _active;
    await active.leaveRoom();
    await _stopNearby();
    _active = engine;
  }

  @override
  void dispose() {
    unawaited(_stopNearby());
    unawaited(_engineChanges.cancel());
    engine.dispose();
    _changes.close();
  }
}
