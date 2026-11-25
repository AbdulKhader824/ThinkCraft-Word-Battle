import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';

import '../../models/bomb_room.dart';
import '../../models/player.dart';
import '../game_service.dart';
import '../rules/bomb_puzzles.dart';
import '../rules/bomb_rules.dart';
import '../rules/room_input_rules.dart';

/// Runs a Pass the Bomb room on the host's phone: the fuse, the puzzles,
/// passing and lives. Moves from every phone come in through the methods
/// that take a player id; [roomFor] gives each player only what they may
/// see.
///
/// When the bomb goes off is only known here, never sent to any phone,
/// the host's screen included.
class BombEngine {
  BombEngine({Random? random}) : _random = random ?? Random();

  /// The host's own player id.
  static const hostId = 'host';

  final Random _random;
  final _changes = StreamController<BombRoom?>.broadcast();

  BombRoom? _room;
  int _nextGuestNumber = 1;

  /// When the lit bomb goes off.
  DateTime? _fuseEnd;
  Timer? _fuseTimer;
  Timer? _hurryTimer;
  Timer? _stageTimer;

  /// The whole room, as the host's phone knows it. Screens use [roomFor].
  BombRoom? get room => _room;

  Stream<BombRoom?> get roomChanges => _changes.stream;

  /// When the bomb goes off, for tests.
  DateTime? get fuseEnd => _fuseEnd;

  // ----------------------------------------------------------------- rooms

  /// Opens a room. An online room passes the [code] the relay holds for it.
  void createRoom({
    required String hostName,
    required int avatarIndex,
    required int capacity,
    required BombSettings settings,
    String? code,
  }) {
    _clearTimers();
    _nextGuestNumber = 1;
    _publish(
      BombRoom(
        code: code ?? _newCode(),
        settings: settings,
        capacity: capacity.clamp(
          BombRoom.minPlayers,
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
      ),
    );
  }

  /// Adds a player from another phone to the lobby, and returns their id.
  String addPlayer({required String name, required int avatarIndex}) {
    final room = _room;
    if (room == null) throw const JoinRefused('That room has closed.');
    if (room.phase != BombPhase.lobby) {
      throw const JoinRefused('That game has already started.');
    }
    if (room.players.length >= room.capacity) {
      throw const JoinRefused('That room is full.');
    }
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

  /// A player's phone lost its connection, or came back. A holder who goes
  /// away passes the bomb on, so the game doesn't wait for them.
  void setAway(String playerId, {required bool away}) {
    final room = _room;
    if (room == null || !hasPlayer(playerId)) return;
    if (away && room.phase == BombPhase.lobby) {
      removePlayer(playerId);
      return;
    }
    if (away == room.awayIds.contains(playerId)) return;
    _publish(
      room.copyWith(
        awayIds: away
            ? {...room.awayIds, playerId}
            : ({...room.awayIds}..remove(playerId)),
      ),
    );
    if (away && _room!.phase == BombPhase.fuse && _room!.holderId == playerId) {
      _passFrom(playerId, solved: false);
    }
  }

  /// A player left on purpose. If the host leaves, or fewer than two
  /// players are left in a game, the room closes.
  void removePlayer(String playerId) {
    final room = _room;
    if (room == null || !hasPlayer(playerId)) return;
    if (playerId == hostId) {
      close();
      return;
    }
    final players = [
      for (final player in room.players)
        if (player.id != playerId) player,
    ];
    if (room.phase != BombPhase.lobby && players.length < BombRoom.minPlayers) {
      close();
      return;
    }
    final wasHolder = room.holderId == playerId;
    _publish(
      room.copyWith(
        players: players,
        awayIds: {...room.awayIds}..remove(playerId),
        livesLost: {...room.livesLost}..remove(playerId),
        outIds: [...room.outIds]..remove(playerId),
        passes: {...room.passes}..remove(playerId),
        passerId: room.passerId == playerId ? () => null : null,
      ),
    );
    final now = _room!;
    if (now.phase != BombPhase.fuse) return;
    if (now.stillIn.length < BombRoom.minPlayers) {
      _finish();
    } else if (wasHolder) {
      _passFrom(playerId, solved: false);
    }
  }

  void setReady(String playerId, bool isReady) {
    final room = _room;
    if (room == null || room.phase != BombPhase.lobby) return;
    if (playerId == hostId) return;
    _publish(
      room.copyWith(
        players: [
          for (final player in room.players)
            player.id == playerId ? player.copyWith(isReady: isReady) : player,
        ],
      ),
    );
  }

  /// The host starts the game once everyone is ready.
  void startGame(String playerId) {
    final room = _room;
    if (room == null || playerId != hostId) return;
    if (room.phase != BombPhase.lobby || !room.canStart) return;
    _publish(_freshGame(room).copyWith(awayIds: const {}));
    _lightBomb();
  }

  /// After the results, the host plays again with the same players.
  void newGame(String playerId) {
    final room = _room;
    if (room == null || playerId != hostId) return;
    if (room.phase != BombPhase.results) return;
    if (room.players.length < BombRoom.minPlayers) return;
    _publish(_freshGame(room));
    _lightBomb();
  }

  BombRoom _freshGame(BombRoom room) => room.copyWith(
    bombNumber: 0,
    livesLost: const {},
    outIds: const [],
    passes: const {},
    poppedId: () => null,
  );

  // ------------------------------------------------------------------ fuse

  void _lightBomb() {
    _clearTimers();
    final room = _room!;
    final holder = BombRules.firstHolder(room, _random);
    if (holder == null) {
      _finish();
      return;
    }
    final shortest = BombRoom.fuseShortest.inMilliseconds;
    final longest = BombRoom.fuseLongest.inMilliseconds;
    final fuse = Duration(
      milliseconds: shortest + _random.nextInt(longest - shortest + 1),
    );
    _fuseEnd = clock.now().add(fuse);
    _publish(
      room.copyWith(
        phase: BombPhase.fuse,
        bombNumber: room.bombNumber + 1,
        holderId: () => holder,
        passerId: () => null,
        puzzle: () => BombPuzzles.make(room.settings.level, _random),
        puzzleNumber: room.puzzleNumber + 1,
        lockedUntil: () => null,
        deadline: () => null,
        hurry: false,
        poppedId: () => null,
      ),
    );
    _fuseTimer = Timer(fuse, _boom);
    _hurryTimer = Timer(fuse - BombRoom.hurryTime, _hurryUp);
  }

  void _hurryUp() {
    final room = _room;
    if (room == null || room.phase != BombPhase.fuse || room.hurry) return;
    _publish(room.copyWith(hurry: true));
  }

  /// The holder's answer to puzzle [puzzleNumber]. Right passes the bomb
  /// on; wrong gives a new puzzle after a short lock.
  void answer(String playerId, int puzzleNumber, int choice) {
    final room = _room;
    if (room == null || room.phase != BombPhase.fuse) return;
    if (room.holderId != playerId || room.puzzleNumber != puzzleNumber) return;
    final locked = room.lockedUntil;
    if (locked != null && clock.now().isBefore(locked)) return;
    final puzzle = room.puzzle!;
    if (choice == puzzle.answer) {
      _passFrom(playerId, solved: true);
    } else {
      _publish(
        room.copyWith(
          puzzle: () => BombPuzzles.make(room.settings.level, _random),
          puzzleNumber: room.puzzleNumber + 1,
          lockedUntil: () => clock.now().add(BombRoom.wrongLock),
        ),
      );
    }
  }

  /// The bomb moves on from [from]: they solved their puzzle, or they
  /// went away or left.
  void _passFrom(String from, {required bool solved}) {
    final room = _room!;
    final next = BombRules.nextHolder(room, from, _random);
    if (next == null) return;
    _publish(
      room.copyWith(
        holderId: () => next,
        passerId: () => solved ? from : null,
        puzzle: () => BombPuzzles.make(room.settings.level, _random),
        puzzleNumber: room.puzzleNumber + 1,
        lockedUntil: () => null,
        passes: solved ? {...room.passes, from: room.passesOf(from) + 1} : null,
      ),
    );
  }

  void _boom() {
    _clearTimers();
    final room = _room;
    if (room == null || room.phase != BombPhase.fuse) return;
    final popped = room.holderId!;
    final lost = (room.livesLost[popped] ?? 0) + 1;
    final out = lost >= room.settings.lives;
    _fuseEnd = null;
    _publish(
      room.copyWith(
        phase: BombPhase.boom,
        poppedId: () => popped,
        livesLost: {...room.livesLost, popped: lost},
        outIds: out ? [...room.outIds, popped] : null,
        holderId: () => null,
        passerId: () => null,
        puzzle: () => null,
        lockedUntil: () => null,
        hurry: false,
        deadline: () => clock.now().add(BombRoom.boomTime),
      ),
    );
    _stageTimer = Timer(BombRoom.boomTime, _afterBoom);
  }

  void _afterBoom() {
    final room = _room;
    if (room == null || room.phase != BombPhase.boom) return;
    if (room.stillIn.length < BombRoom.minPlayers) {
      _finish();
    } else {
      _lightBomb();
    }
  }

  /// One player is left standing.
  void _finish() {
    _clearTimers();
    final room = _room!;
    _publish(
      room.copyWith(
        phase: BombPhase.results,
        holderId: () => null,
        passerId: () => null,
        puzzle: () => null,
        lockedUntil: () => null,
        hurry: false,
        deadline: () => null,
      ),
    );
  }

  /// Checks the time again, for when the app returns from the background.
  void refresh() {
    final room = _room;
    if (room == null) return;
    final now = clock.now();
    switch (room.phase) {
      case BombPhase.fuse:
        final end = _fuseEnd;
        if (end != null && !now.isBefore(end)) {
          _boom();
        } else if (end != null &&
            !now.isBefore(end.subtract(BombRoom.hurryTime))) {
          _hurryUp();
        }
      case BombPhase.boom:
        final deadline = room.deadline;
        if (deadline != null && !now.isBefore(deadline)) {
          _stageTimer?.cancel();
          _afterBoom();
        }
      case BombPhase.lobby || BombPhase.results:
        break;
    }
  }

  // ----------------------------------------------------------------- views

  /// The room as [playerId] may see it: the puzzle only for the holder.
  BombRoom? roomFor(String playerId) {
    final room = _room;
    if (room == null) return null;
    if (room.holderId == playerId) return room;
    return room.copyWith(puzzle: () => null, lockedUntil: () => null);
  }

  // ---------------------------------------------------------------- inside

  void _publish(BombRoom? room) {
    _room = room;
    if (!_changes.isClosed) _changes.add(room);
  }

  void _clearTimers() {
    _fuseTimer?.cancel();
    _hurryTimer?.cancel();
    _stageTimer?.cancel();
    _fuseTimer = null;
    _hurryTimer = null;
    _stageTimer = null;
  }

  String _newCode() {
    const characters = RoomInputRules.roomCodeCharacters;
    return List.generate(
      RoomInputRules.roomCodeLength,
      (_) => characters[_random.nextInt(characters.length)],
    ).join();
  }

  /// Ends the room for everyone.
  void close() {
    _clearTimers();
    _fuseEnd = null;
    _publish(null);
  }

  void dispose() {
    _clearTimers();
    _changes.close();
  }
}
