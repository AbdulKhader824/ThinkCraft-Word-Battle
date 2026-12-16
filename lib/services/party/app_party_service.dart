import 'dart:async';

import 'package:clock/clock.dart';

import '../../models/party_room.dart';
import '../game_service.dart';
import '../nearby/nearby_discovery.dart';
import '../nearby/nearby_link.dart';
import '../online/online_rooms.dart';
import '../online/relay.dart';
import 'party_channel.dart';
import 'party_client.dart';
import 'party_engine.dart';
import 'party_game.dart';
import 'party_host.dart';
import 'party_service.dart';
import '../rules/party_games.dart';

/// The Party Room service the app uses. A room this phone hosts lives in
/// [engine], with a [PartyHost] so friends' phones can join, and a nearby
/// one is announced with a [RoomBeacon] while it has empty seats. Joining a
/// friend's room uses a [PartyClient].
class AppPartyService implements PartyService {
  AppPartyService({
    required this.engine,
    required this.finder,
    required this.beacon,
    required this.startServer,
    required this.connect,
    required this.findAddress,
    this.online,
    this.onNotice,
    this.nearbyWait = const Duration(seconds: 3),
    this.games = const {},
    this.startWithin = partyStartWithin,
  }) {
    _engineRoom = engine.roomChanges.listen((_) {
      if (_hosting) _publish(room);
    });
  }

  final PartyEngine engine;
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

  /// How long joining listens for the room being announced nearby before
  /// it looks online instead. Rooms are announced about once a second.
  final Duration nearbyWait;

  /// The games this room can play, by id, such as 'pass_the_bomb'.
  final Map<String, PartyGame> games;

  /// How long a game waits for every phone to join before it starts.
  final Duration startWithin;

  /// The game being played on this phone, and the room's game number it
  /// belongs to, so a phone joins each game once.
  PartyGame? _game;
  int _joinedMatch = 0;
  StreamSubscription<Object?>? _gameRoom;

  final _changes = StreamController<PartyRoom?>.broadcast();
  late final StreamSubscription<PartyRoom?> _engineRoom;
  StreamSubscription<PartyRoom?>? _clientRoom;

  PartyHost? _host;
  PartyClient? _client;
  bool _announcing = false;
  String? _hostAddress;
  bool _isOnline = false;

  bool get _hosting => _host != null;

  @override
  PartyRoom? get room => _hosting ? engine.room : _client?.room;

  @override
  Stream<PartyRoom?> get roomChanges => _changes.stream;

  @override
  String? get localPlayerId {
    if (_hosting) return engine.room == null ? null : PartyEngine.hostId;
    return _client?.localPlayerId;
  }

  @override
  String? get hostAddress => _hostAddress;

  @override
  bool get isOnline => _isOnline;

  void _publish(PartyRoom? room) {
    if (!_changes.isClosed) _changes.add(room);
    if (room == null) {
      unawaited(_leaveGame());
    } else if (!_hosting) {
      unawaited(_followHost(room));
    }
    unawaited(_announce(room));
    if (room == null) unawaited(_stop());
  }

  @override
  Future<void> createRoom({
    required String playerName,
    required int avatarIndex,
    required int capacity,
    bool online = false,
  }) async {
    await _leaveCurrent();
    if (online) {
      final rooms = this.online;
      if (rooms == null) {
        throw const JoinRefused('Online rooms need the phone app.');
      }
      final server = await rooms.host(game: NearbyRoomInfo.party);
      _host = PartyHost(engine: engine, server: server)..start();
      _isOnline = true;
      unawaited(server.lost.then((_) => _lost(server)));
      engine.createRoom(
        hostName: playerName,
        avatarIndex: avatarIndex,
        capacity: capacity,
        code: server.code,
        // The relay opened the room a moment ago; a minute early is safe.
        closesAt: clock.now().add(onlineRoomAge - const Duration(minutes: 1)),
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
    _host = PartyHost(engine: engine, server: server)..start();
    _hostAddress = await findAddress();
    engine.createRoom(
      hostName: playerName,
      avatarIndex: avatarIndex,
      capacity: capacity,
    );
  }

  /// The online room's connection is gone for good: the room closes.
  Future<void> _lost(RelayServer server) async {
    if (!identical(_host?.server, server)) return;
    onNotice?.call(
      _hasExpired(engine.room) ? onlineRoomExpired : onlineRoomLost,
    );
    await leaveRoom();
  }

  @override
  Future<void> joinRoom({
    required String playerName,
    required int avatarIndex,
    required String roomCode,
  }) async {
    final nearby = await _findNearby(roomCode);
    final online = this.online;
    if (nearby == null && online == null) {
      throw JoinRefused(
        'No room $roomCode found nearby. Join the same Wi-Fi or hotspot as '
        'the host, then try again.',
      );
    }

    await _leaveCurrent();
    final client = PartyClient(
      connect: nearby != null
          ? connect
          : online!.guest(code: roomCode, game: NearbyRoomInfo.party),
    );
    _client = client;
    _isOnline = nearby == null;
    var last = client.room;
    _clientRoom = client.roomChanges.listen((room) {
      if (!identical(_client, client)) return;
      final before = last;
      if (room == null && before != null) _tellWhyEnded(client, before);
      last = room;
      _publish(room);
    });
    try {
      await client.join(
        address: nearby?.address ?? '',
        port: nearby?.port ?? nearbyGamePort,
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

  /// A friend's room ended without them leaving: says why.
  void _tellWhyEnded(PartyClient client, PartyRoom room) {
    final message = switch (client.endedBy) {
      null => null,
      _ when _hasExpired(room) => onlineRoomExpired,
      PartyEnd.closed => partyClosedBy(room.host.name),
      PartyEnd.lost => partyConnectionLost,
    };
    if (message != null) onNotice?.call(message);
  }

  /// True once an online room has reached the relay's age limit (give or
  /// take the minute [closesAt] was set early, and a slow goodbye).
  static bool _hasExpired(PartyRoom? room) {
    final closesAt = room?.closesAt;
    return closesAt != null &&
        clock.now().isAfter(closesAt.subtract(const Duration(minutes: 1)));
  }

  /// The Party Room with [code] announced on this network, waiting up to
  /// [nearbyWait] to hear it. Null if it isn't nearby.
  Future<NearbyRoomInfo?> _findNearby(String code) async {
    NearbyRoomInfo? match(List<NearbyRoomInfo> rooms) => rooms
        .where((room) => room.code == code && room.game == NearbyRoomInfo.party)
        .firstOrNull;

    try {
      await finder.start();
    } on Object {
      return null;
    }
    try {
      final heard = match(finder.current);
      if (heard != null) return heard;
      return await finder.rooms
          .map(match)
          .firstWhere((room) => room != null)
          .timeout(nearbyWait);
    } on Object {
      // Not announced nearby (or the search stopped): try online.
      return null;
    } finally {
      await finder.stop();
    }
  }

  /// Announces a hosted nearby room while it has empty seats.
  Future<void> _announce(PartyRoom? room) async {
    final wanted =
        _hosting && !_isOnline && room != null && room.emptySeats > 0;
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
        game: NearbyRoomInfo.party,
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
  Future<void> setPicking(bool picking) async {
    if (_hosting) engine.setPicking(picking);
  }

  @override
  Future<void> pickGame(String game, Map<String, Object?> settings) async {
    if (_hosting) engine.pickGame(game, settings);
  }

  @override
  Future<void> setReady(bool ready) async {
    if (!_hosting) await _client?.setReady(ready);
  }

  @override
  bool get inGame => _game != null;

  @override
  Future<void> startGame() async {
    final room = engine.room;
    final game = room?.game;
    final host = _host;
    if (!_hosting || room == null || game == null || host == null) return;
    final party = games[game];
    if (party == null || !PartyGames.canStart(room)) return;

    // The game's server is ready before friends hear the game started, so
    // their phones find it there.
    final server = ChannelServer();
    host.games = server;
    final playing = {
      for (final player in room.players)
        if (!room.isAway(player.id)) player.id,
    };
    final me = room.host;
    await party.hostInParty(
      server: server,
      code: room.code,
      hostName: me.name,
      avatarIndex: me.avatarIndex,
      capacity: room.capacity,
      settings: room.settings ?? PartyGames.defaults(game),
      expected: playing.length,
      online: _isOnline,
      startWithin: startWithin,
    );
    _watchGame(party);
    engine.startGame();
  }

  /// A friend's phone: when the host starts a game this phone plays in,
  /// join it.
  Future<void> _followHost(PartyRoom room) async {
    final client = _client;
    final myId = client?.localPlayerId;
    final me = room.playerOrNull(myId);
    final party = games[room.game];
    if (client == null || me == null || party == null) return;
    if (!room.isPlaying || !room.playingIds.contains(me.id)) return;
    if (room.match == _joinedMatch) return;
    _joinedMatch = room.match;
    try {
      _watchGame(party);
      await party.joinInParty(
        connect: (_, _) => client.openChannel(),
        code: room.code,
        playerName: me.name,
        avatarIndex: me.avatarIndex,
        online: _isOnline,
      );
    } on Object {
      // This phone missed the game; it waits in the room for the next.
      _game = null;
    }
  }

  /// Notices the game ending on this phone. On the host's phone that ends
  /// it for the room, and everyone gets ready for the next one.
  void _watchGame(PartyGame party) {
    _game = party;
    unawaited(_gameRoom?.cancel());
    _gameRoom = party.roomChanges.listen((_) {
      if (party.room != null || !identical(_game, party)) return;
      _game = null;
      unawaited(_gameRoom?.cancel());
      _gameRoom = null;
      if (_hosting) {
        final server = _host?.games;
        _host?.games = null;
        unawaited(server?.close());
        engine.endGame();
      }
    });
  }

  @override
  Future<void> backToRoom() => _leaveGame();

  Future<void> _leaveGame() async {
    final party = _game;
    if (party != null && party.room != null) await party.leaveRoom();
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
