/// Every game in PlayPals, in the order the hub shows them.
///
/// A game becomes playable by giving it a [GameInfo.route]. Until then the
/// hub shows it as Coming soon. Ideas not started yet wait in
/// [GameCatalog.later], off the hub.
library;

/// What a game needs to be played.
enum GameDevices {
  /// Everyone plays on their own phone, in a shared room.
  everyPhone('Every player uses their phone'),

  /// The group shares one phone, so there's no room to make.
  onePhone('Just one phone needed');

  const GameDevices(this.label);

  final String label;
}

/// One game card in the hub.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.name,
    required this.tagline,
    required this.devices,
    this.route,
  });

  /// Also names the card picture, `assets/images/games/<id>.webp`.
  final String id;
  final String name;

  /// One short line about how the game plays.
  final String tagline;
  final GameDevices devices;

  /// Where Play goes. Null while the game is still being made.
  final String? route;

  bool get isPlayable => route != null;

  String get picture => 'assets/images/games/$id.webp';
}

abstract final class GameCatalog {
  /// Games where everyone plays on their own phone, in a room: the Party
  /// Room tab.
  static List<GameInfo> get partyGames => [
    for (final game in games)
      if (game.devices == GameDevices.everyPhone) game,
  ];

  /// Games for one phone passed around: the One Phone tab.
  static List<GameInfo> get onePhoneGames => [
    for (final game in games)
      if (game.devices == GameDevices.onePhone) game,
  ];

  /// The game with [id], such as 'pass_the_bomb'.
  static GameInfo byId(String id) => games.firstWhere((game) => game.id == id);

  /// The card picture of the hub game that opens [route].
  static String pictureFor(String route) =>
      games.firstWhere((game) => game.route == route).picture;

  static const wordBattleRoute = '/word-battle';
  static const guessTheDrawingRoute = '/guess-the-drawing';
  static const theImpostorRoute = '/the-impostor';
  static const mostLikelyToRoute = '/most-likely-to';
  static const truthOrDareRoute = '/truth-or-dare';
  static const passTheBombRoute = '/pass-the-bomb';
  static const dumbCharadesRoute = '/dumb-charades';

  /// The games on the hub: the playable ones, then the next ones coming.
  static const games = [
    GameInfo(
      id: 'word_battle',
      name: 'Word Battle',
      tagline: 'A letter drops. Find a name, place, animal and more, fast!',
      devices: GameDevices.everyPhone,
      route: wordBattleRoute,
    ),
    GameInfo(
      id: 'guess_the_drawing',
      name: 'Guess the Drawing',
      tagline: 'One player draws, and everyone races to guess it.',
      devices: GameDevices.everyPhone,
      route: guessTheDrawingRoute,
    ),
    GameInfo(
      id: 'the_impostor',
      name: 'The Impostor',
      tagline: 'Everyone knows the secret word except one. Who is it?',
      devices: GameDevices.everyPhone,
      route: theImpostorRoute,
    ),
    GameInfo(
      id: 'most_likely_to',
      name: 'Most Likely To...',
      tagline: 'Vote for who fits each funny question best.',
      devices: GameDevices.everyPhone,
      route: mostLikelyToRoute,
    ),
    GameInfo(
      id: 'truth_or_dare',
      name: 'Truth or Dare',
      tagline: 'Spin to pick a player, then answer a truth or do a dare.',
      devices: GameDevices.onePhone,
      route: truthOrDareRoute,
    ),
    GameInfo(
      id: 'pass_the_bomb',
      name: 'Pass the Bomb',
      tagline: 'Solve a quick puzzle to pass the bomb before it pops!',
      devices: GameDevices.everyPhone,
      route: passTheBombRoute,
    ),
    GameInfo(
      id: 'dumb_charades',
      name: 'Dumb Charades',
      tagline: 'Act out Malayalam movie titles before time runs out.',
      devices: GameDevices.onePhone,
      route: dumbCharadesRoute,
    ),
  ];

  /// Game ideas kept for later, not shown on the hub. To work on one, move
  /// it into [games], where it shows as Coming soon until it has a route.
  static const later = [
    GameInfo(
      id: 'card_game',
      name: 'Colour Rush',
      tagline: 'Match colours and numbers. Skip, reverse and draw!',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'ludo',
      name: 'Ludo',
      tagline: 'Roll the dice, race your tokens home and cut others.',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'two_truths_one_lie',
      name: 'Two Truths, One Lie',
      tagline: 'Share three facts about you. Can they spot the fake?',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'tap_tug_of_war',
      name: 'Tap Tug-of-War',
      tagline: 'Tap as fast as you can to pull the rope to your side!',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'bluff_it',
      name: 'Bluff It',
      tagline: 'Write fake answers to fool friends, then find the real one.',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'complete_the_lyrics',
      name: 'Complete the Lyrics',
      tagline: 'Sing the missing line of the song before the timer ends.',
      devices: GameDevices.onePhone,
    ),
    GameInfo(
      id: 'turtle_elephant_goat',
      name: 'Turtle Elephant Goat',
      tagline: 'Pass cards around. Three of a kind? Tap first to win!',
      devices: GameDevices.everyPhone,
    ),
    GameInfo(
      id: 'who_am_i',
      name: 'Who Am I?',
      tagline: 'Hold the phone to your head and ask questions to guess.',
      devices: GameDevices.onePhone,
    ),
  ];
}
