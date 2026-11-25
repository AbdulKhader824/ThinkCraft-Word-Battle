import 'dart:math';

import '../../models/bomb_room.dart';

/// Makes Pass the Bomb's quick puzzles: sums, counting, number patterns,
/// odd one out and opposites, each with four answers to tap.
///
/// Every puzzle is made fresh from a [Random], so they rarely repeat, and
/// each has exactly one right answer: the word groups never share a word
/// that could fit two of them.
abstract final class BombPuzzles {
  static BombPuzzle make(PuzzleLevel level, Random random) {
    final kinds = switch (level) {
      PuzzleLevel.easy => [_count, _add, _subtract, _next, _oddOneOut],
      PuzzleLevel.medium => [
        _add,
        _subtract,
        _times,
        _next,
        _oddOneOut,
        _opposite,
      ],
      PuzzleLevel.hard => [
        _add,
        _subtract,
        _times,
        _divide,
        _next,
        _oddOneOut,
        _opposite,
      ],
    };
    return kinds[random.nextInt(kinds.length)](level, random);
  }

  // --------------------------------------------------------------- numbers

  static int _upTo(PuzzleLevel level) => switch (level) {
    PuzzleLevel.easy => 10,
    PuzzleLevel.medium => 30,
    PuzzleLevel.hard => 60,
  };

  static BombPuzzle _add(PuzzleLevel level, Random random) {
    final top = _upTo(level);
    final a = 1 + random.nextInt(top);
    final b = 1 + random.nextInt(top);
    return _numbers('$a + $b = ?', a + b, random);
  }

  static BombPuzzle _subtract(PuzzleLevel level, Random random) {
    final top = _upTo(level) * 2;
    final a = 3 + random.nextInt(top - 2);
    final b = 1 + random.nextInt(a - 1);
    return _numbers('$a − $b = ?', a - b, random);
  }

  static BombPuzzle _times(PuzzleLevel level, Random random) {
    final tables = level == PuzzleLevel.hard
        ? [3, 4, 6, 7, 8, 9, 11, 12]
        : [2, 3, 4, 5, 10];
    final a = tables[random.nextInt(tables.length)];
    final b = 2 + random.nextInt(level == PuzzleLevel.hard ? 11 : 9);
    return _numbers('$a × $b = ?', a * b, random);
  }

  static BombPuzzle _divide(PuzzleLevel level, Random random) {
    final b = 2 + random.nextInt(8);
    final answer = 2 + random.nextInt(11);
    return _numbers('${b * answer} ÷ $b = ?', answer, random);
  }

  static BombPuzzle _count(PuzzleLevel level, Random random) {
    const things = ['🍎', '⭐', '🐟', '🎈', '🌸', '🚗', '🍩', '🐞'];
    final thing = things[random.nextInt(things.length)];
    final count = 3 + random.nextInt(7);
    return _numbers('How many?\n${thing * count}', count, random);
  }

  /// What comes next in a pattern, such as 2, 4, 6, 8, ?
  static BombPuzzle _next(PuzzleLevel level, Random random) {
    final List<int> shown;
    final int answer;
    switch (level) {
      case PuzzleLevel.easy:
        final steps = [1, 2, 5, 10];
        final step = steps[random.nextInt(steps.length)];
        final start = step * random.nextInt(4) + random.nextInt(3);
        shown = [for (var i = 0; i < 4; i++) start + step * i];
        answer = start + step * 4;
      case PuzzleLevel.medium:
        final step = 2 + random.nextInt(8);
        final down = random.nextBool();
        final start = down ? step * 5 + random.nextInt(20) : random.nextInt(20);
        final move = down ? -step : step;
        shown = [for (var i = 0; i < 4; i++) start + move * i];
        answer = start + move * 4;
      case PuzzleLevel.hard:
        if (random.nextBool()) {
          // Doubling: 3, 6, 12, 24, ?
          final start = 1 + random.nextInt(5);
          shown = [for (var i = 0; i < 4; i++) start * (1 << i)];
          answer = start * 16;
        } else {
          // Growing steps: 1, 2, 4, 7, ? (add 1, 2, 3, then 4)
          final start = random.nextInt(10);
          shown = [start];
          for (var i = 1; i < 4; i++) {
            shown.add(shown.last + i);
          }
          answer = shown.last + 4;
        }
    }
    return _numbers('${shown.join(', ')}, ?', answer, random);
  }

  /// [answer] and three near misses, shuffled.
  static BombPuzzle _numbers(String prompt, int answer, Random random) {
    final wrong = <int>{};
    const offsets = [1, 2, 3, 4, 5, 10];
    while (wrong.length < 3) {
      final offset = offsets[random.nextInt(offsets.length)];
      final guess = random.nextBool() ? answer + offset : answer - offset;
      if (guess >= 0 && guess != answer) wrong.add(guess);
    }
    return _shuffled(prompt, '$answer', [for (final n in wrong) '$n'], random);
  }

  // ----------------------------------------------------------------- words

  /// Groups for odd one out. No word could belong to two groups.
  static const groups = {
    'animals': [
      'Dog',
      'Cat',
      'Lion',
      'Tiger',
      'Horse',
      'Rabbit',
      'Monkey',
      'Zebra',
      'Elephant',
      'Bear',
    ],
    'fruits': [
      'Apple',
      'Banana',
      'Mango',
      'Pear',
      'Cherry',
      'Melon',
      'Pineapple',
      'Papaya',
      'Guava',
      'Strawberry',
    ],
    'colours': [
      'Red',
      'Blue',
      'Green',
      'Yellow',
      'Purple',
      'Pink',
      'Brown',
      'Black',
      'White',
    ],
    'vehicles': [
      'Car',
      'Bus',
      'Train',
      'Bicycle',
      'Boat',
      'Plane',
      'Truck',
      'Scooter',
      'Ship',
    ],
    'shapes': ['Circle', 'Square', 'Triangle', 'Rectangle', 'Oval', 'Hexagon'],
    'sports': [
      'Football',
      'Cricket',
      'Tennis',
      'Hockey',
      'Golf',
      'Badminton',
      'Basketball',
      'Swimming',
    ],
    'instruments': ['Drum', 'Guitar', 'Piano', 'Flute', 'Violin', 'Trumpet'],
  };

  static BombPuzzle _oddOneOut(PuzzleLevel level, Random random) {
    final names = groups.keys.toList();
    final same = names[random.nextInt(names.length)];
    final others = [...names]..remove(same);
    final different = others[random.nextInt(others.length)];
    final three = [...groups[same]!]..shuffle(random);
    final odd = groups[different]![random.nextInt(groups[different]!.length)];
    return _shuffled(
      'Which one doesn\'t belong?',
      odd,
      three.take(3).toList(),
      random,
    );
  }

  /// Pairs of opposites, each word with only one opposite here.
  static const opposites = [
    ('Hot', 'Cold'),
    ('Big', 'Small'),
    ('Up', 'Down'),
    ('Fast', 'Slow'),
    ('Happy', 'Sad'),
    ('Day', 'Night'),
    ('Open', 'Closed'),
    ('Full', 'Empty'),
    ('Loud', 'Quiet'),
    ('Early', 'Late'),
    ('Wet', 'Dry'),
    ('Hard', 'Soft'),
    ('Push', 'Pull'),
    ('Win', 'Lose'),
    ('Tall', 'Short'),
    ('In', 'Out'),
    ('Give', 'Take'),
    ('Laugh', 'Cry'),
  ];

  static BombPuzzle _opposite(PuzzleLevel level, Random random) {
    final pairs = [...opposites]..shuffle(random);
    final (a, b) = pairs.first;
    final flip = random.nextBool();
    final word = flip ? b : a;
    final answer = flip ? a : b;
    final wrong = [
      for (final (x, y) in pairs.skip(1).take(3)) random.nextBool() ? x : y,
    ];
    return _shuffled(
      'Opposite of ${word.toUpperCase()}?',
      answer,
      wrong,
      random,
    );
  }

  static BombPuzzle _shuffled(
    String prompt,
    String answer,
    List<String> wrong,
    Random random,
  ) {
    final options = [answer, ...wrong]..shuffle(random);
    return BombPuzzle(
      prompt: prompt,
      options: options,
      answer: options.indexOf(answer),
    );
  }
}
