import '../../models/bomb_room.dart';
import '../../models/category.dart';
import '../../models/drawing_room.dart';
import '../../models/game_settings.dart';
import '../../models/impostor_room.dart';
import '../../models/most_likely_room.dart';
import '../../models/party_room.dart';

/// The games a Party Room can play, and their settings as they travel
/// between phones: the same JSON each game's own codec uses, so a game
/// started from the room (phase 4) reads them unchanged.
///
/// Games are named by the ids rooms and the hub share, such as
/// [passTheBomb].
abstract final class PartyGames {
  static const wordBattle = 'word_battle';
  static const guessTheDrawing = 'guess_the_drawing';
  static const theImpostor = 'the_impostor';
  static const mostLikelyTo = 'most_likely_to';
  static const passTheBomb = 'pass_the_bomb';

  static const all = [
    wordBattle,
    guessTheDrawing,
    theImpostor,
    mostLikelyTo,
    passTheBomb,
  ];

  /// The fewest players a game needs.
  static int minPlayers(String game) => switch (game) {
    theImpostor => ImpostorRoom.minPlayers,
    mostLikelyTo => MostLikelyRoom.minPlayers,
    _ => 2,
  };

  /// Each game's standard settings, as JSON.
  static Map<String, Object?> defaults(String game) => switch (game) {
    wordBattle => encodeWordBattle(
      GameSettings(categories: Category.startingPicks),
    ),
    guessTheDrawing => encodeDrawing(DrawingSettings()),
    theImpostor => encodeImpostor(ImpostorSettings()),
    mostLikelyTo => encodeMostLikely(MostLikelySettings()),
    passTheBomb => encodeBomb(BombSettings()),
    _ => throw ArgumentError.value(game, 'game', 'Not a party game.'),
  };

  /// Checks [settings] make sense for [game], throwing if not, so a guest
  /// can't send the host nonsense.
  static void check(String game, Map<String, Object?> settings) {
    switch (game) {
      case wordBattle:
        wordBattleSettings(settings);
      case guessTheDrawing:
        drawingSettings(settings);
      case theImpostor:
        impostorSettings(settings);
      case mostLikelyTo:
        mostLikelySettings(settings);
      case passTheBomb:
        bombSettings(settings);
      default:
        throw ArgumentError.value(game, 'game', 'Not a party game.');
    }
  }

  /// The settings in a few words, for the lobby.
  static String describe(String game, Map<String, Object?> settings) {
    String plural(int count, String one, [String? many]) =>
        count == 1 ? '1 $one' : '$count ${many ?? '${one}s'}';
    switch (game) {
      case wordBattle:
        final s = wordBattleSettings(settings);
        return '${plural(s.rounds, 'round')} · ${s.answerSeconds} seconds · '
            '${plural(s.categories.length, 'category', 'categories')}';
      case guessTheDrawing:
        final s = drawingSettings(settings);
        return '${plural(s.rounds, 'round')} · ${s.drawSeconds} seconds to '
            'draw · ${s.wordLevel.label} words';
      case theImpostor:
        final s = impostorSettings(settings);
        return '${plural(s.rounds, 'round')} · ${s.clueSeconds} seconds a '
            'clue · ${plural(s.clueTurns, 'clue turn')}';
      case mostLikelyTo:
        final s = mostLikelySettings(settings);
        final topics = s.topics.length == MostLikelyTopic.values.length
            ? 'every topic'
            : plural(s.topics.length, 'topic');
        return '${s.questions} questions · $topics';
      case passTheBomb:
        final s = bombSettings(settings);
        return '${plural(s.lives, 'life', 'lives')} each '
            '· ${s.level.label} puzzles';
      default:
        return '';
    }
  }

  /// Whether the host can start [room]'s game: one is picked, enough
  /// players are here for it, and every guest here is ready. Players who
  /// are away don't hold the room up.
  static bool canStart(PartyRoom room) {
    final game = room.game;
    if (game == null) return false;
    final here = room.players.where((player) => !room.isAway(player.id));
    return here.length >= minPlayers(game) &&
        here.every((player) => player.isHost || player.isReady);
  }

  // ------------------------------------------------------------ Word Battle

  static Map<String, Object?> encodeWordBattle(GameSettings s) => {
    'rounds': s.rounds,
    'answerSeconds': s.answerSeconds,
    'categories': [for (final c in s.categories) c.name],
    'answerCheck': s.answerCheck.name,
    'botLevel': s.botLevel.name,
  };

  static GameSettings wordBattleSettings(Map<String, Object?> json) =>
      GameSettings(
        rounds: json['rounds']! as int,
        answerSeconds: json['answerSeconds']! as int,
        categories: [
          for (final name in json['categories']! as List<Object?>)
            Category.values.byName(name! as String),
        ],
        answerCheck: AnswerCheck.values.byName(json['answerCheck']! as String),
        botLevel: BotLevel.values.byName(json['botLevel']! as String),
      );

  // ------------------------------------------------------ Guess the Drawing

  static Map<String, Object?> encodeDrawing(DrawingSettings s) => {
    'rounds': s.rounds,
    'seconds': s.drawSeconds,
    'level': s.wordLevel.name,
  };

  static DrawingSettings drawingSettings(Map<String, Object?> json) =>
      DrawingSettings(
        rounds: json['rounds']! as int,
        drawSeconds: json['seconds']! as int,
        wordLevel: WordLevel.values.byName(json['level']! as String),
      );

  // ----------------------------------------------------------- The Impostor

  static Map<String, Object?> encodeImpostor(ImpostorSettings s) => {
    'rounds': s.rounds,
    'seconds': s.clueSeconds,
    'turns': s.clueTurns,
    'topics': [for (final topic in s.topics) topic.name],
  };

  static ImpostorSettings impostorSettings(Map<String, Object?> json) =>
      ImpostorSettings(
        rounds: json['rounds']! as int,
        clueSeconds: json['seconds']! as int,
        clueTurns: json['turns']! as int,
        topics: {
          for (final name in json['topics']! as List<Object?>)
            ImpostorTopic.values.byName(name! as String),
        },
      );

  // ------------------------------------------------------ Most Likely To...

  static Map<String, Object?> encodeMostLikely(MostLikelySettings s) => {
    'questions': s.questions,
    'topics': [for (final topic in s.topics) topic.name],
  };

  static MostLikelySettings mostLikelySettings(Map<String, Object?> json) =>
      MostLikelySettings(
        questions: json['questions']! as int,
        topics: {
          for (final name in json['topics']! as List<Object?>)
            MostLikelyTopic.values.byName(name! as String),
        },
      );

  // ---------------------------------------------------------- Pass the Bomb

  static Map<String, Object?> encodeBomb(BombSettings s) => {
    'lives': s.lives,
    'level': s.level.name,
  };

  static BombSettings bombSettings(Map<String, Object?> json) => BombSettings(
    lives: json['lives']! as int,
    level: PuzzleLevel.values.byName(json['level']! as String),
  );
}
