import 'dart:async';
import 'dart:math';

import '../../models/party_room.dart';
import '../../models/player.dart';
import '../game_service.dart';
import '../rules/party_games.dart';
import '../rules/room_input_rules.dart';

/// Keeps a Party Room on the host's phone: who is in it, who is away, and
/// whether it is still open. Moves from every phone come in through the
/// methods that take a player id.
class PartyEngine {
  PartyEngine({Random? random}) : _random = random ?? Random();

  /// The host's own player id.
  static const hostId = 'host';

  final Random _random;
  final _changes = StreamController<PartyRoom?>.broadcast();

  PartyRoom? _room;
  int _nextGuestNumber = 1;

  PartyRoom? get room => _room;

  Stream<PartyRoom?> get roomChanges => _changes.stream;

  /// Opens a room. An online room passes the [code] the relay holds for
  /// it, and when the relay will close it ([closesAt]).
  void createRoom({
    required String hostName,
    required int avatarIndex,
    required int capacity,
    String? code,
    DateTime? closesAt,
  }) {
    _nextGuestNumber = 1;
    _publish(
      PartyRoom(
        code: code ?? _newCode(),
        capacity: capacity.clamp(
          PartyRoom.minPlayers,
          RoomInputRules.maxPlayers,
        ),
        players: [
          Player(
            id: hostId,
            name: hostName,
            avatarIndex: avatarIndex,
            isHost: true,
            isReady: true,
          ),
        ],
        closesAt: closesAt,
      ),
    );
  }

  /// Adds a player from another phone, and returns their id.
  String addPlayer({required String name, required int avatarIndex}) {
    final room = _room;
    if (room == null) throw const JoinRefused('That room has closed.');
    if (room.emptySeats <= 0) throw const JoinRefused('That room is full.');
    final id = 'guest-${_nextGuestNumber++}';
    _publish(
      room.copyWith(
        players: [
          ...room.players,
          Player(id: id, name: name, avatarIndex: avatarIndex),
        ],
      ),
    );
    return id;
  }

  bool hasPlayer(String playerId) => _room?.playerOrNull(playerId) != null;

  /// A player's phone lost its connection, or came back. Unlike a single
  /// game's lobby, a Party Room keeps their seat: friends drift in and out
  /// over an evening, and come back as the same player.
  void setAway(String playerId, {required bool away}) {
    final room = _room;
    if (room == null || !hasPlayer(playerId) || playerId == hostId) return;
    if (away == room.isAway(playerId)) return;
    _publish(
      room.copyWith(
        awayIds: away
            ? {...room.awayIds, playerId}
            : ({...room.awayIds}..remove(playerId)),
      ),
    );
  }

  /// A player left on purpose. The host leaving closes the room.
  void removePlayer(String playerId) {
    final room = _room;
    if (room == null || !hasPlayer(playerId)) return;
    if (playerId == hostId) {
      close();
      return;
    }
    _publish(
      room.copyWith(
        players: [
          for (final player in room.players)
            if (player.id != playerId) player,
        ],
        awayIds: {...room.awayIds}..remove(playerId),
        playingIds: {...room.playingIds}..remove(playerId),
      ),
    );
  }

  /// The host is choosing a game, or stopped choosing.
  void setPicking(bool picking) {
    final room = _room;
    if (room == null || room.picking == picking || room.isPlaying) return;
    _publish(room.copyWith(picking: picking));
  }

  /// The host picked [game] with [settings]. Everyone else gets ready
  /// again, since they agreed to play something else.
  void pickGame(String game, Map<String, Object?> settings) {
    final room = _room;
    if (room == null || room.isPlaying) return;
    PartyGames.check(game, settings);
    _publish(
      room.copyWith(
        game: game,
        settings: settings,
        picking: false,
        players: [
          for (final player in room.players)
            player.isHost ? player : player.copyWith(isReady: false),
        ],
      ),
    );
  }

  /// A guest is ready to play the picked game, or not any more.
  void setReady(String playerId, bool ready) {
    final room = _room;
    final player = room?.playerOrNull(playerId);
    if (room == null || player == null || player.isHost) return;
    if (room.game == null || room.isPlaying || player.isReady == ready) {
      return;
    }
    _publish(
      room.copyWith(
        players: [
          for (final p in room.players)
            p.id == playerId ? p.copyWith(isReady: ready) : p,
        ],
      ),
    );
  }

  /// The host starts the picked game with everyone here, and returns who
  /// plays. Throws if it can't start yet.
  Set<String> startGame() {
    final room = _room;
    if (room == null || room.isPlaying || !PartyGames.canStart(room)) {
      throw StateError('The game can not start yet.');
    }
    final playing = {
      for (final player in room.players)
        if (!room.isAway(player.id)) player.id,
    };
    _publish(
      room.copyWith(playingIds: playing, match: room.match + 1, picking: false),
    );
    return playing;
  }

  /// The game is over, or was ended: everyone is back in the room, and
  /// gets ready again for whatever is next.
  void endGame() {
    final room = _room;
    if (room == null || !room.isPlaying) return;
    _publish(
      room.copyWith(
        playingIds: const {},
        players: [
          for (final player in room.players)
            player.isHost ? player : player.copyWith(isReady: false),
        ],
      ),
    );
  }

  /// Ends the room for everyone.
  void close() => _publish(null);

  void _publish(PartyRoom? room) {
    _room = room;
    if (!_changes.isClosed) _changes.add(room);
  }

  String _newCode() {
    const characters = RoomInputRules.roomCodeCharacters;
    return List.generate(
      RoomInputRules.roomCodeLength,
      (_) => characters[_random.nextInt(characters.length)],
    ).join();
  }

  void dispose() => _changes.close();
}
