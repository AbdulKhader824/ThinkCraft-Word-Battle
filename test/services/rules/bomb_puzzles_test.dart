import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/models/bomb_room.dart';
import 'package:thinkcraft_word_battle/services/rules/bomb_puzzles.dart';
import 'package:thinkcraft_word_battle/services/rules/rude_words.dart';

/// Works out a number puzzle's answer from its prompt, to check it.
int? _solve(String prompt) {
  final sum = RegExp(r'^(\d+) ([+−×÷]) (\d+) = \?$').firstMatch(prompt);
  if (sum != null) {
    final a = int.parse(sum[1]!);
    final b = int.parse(sum[3]!);
    return switch (sum[2]) {
      '+' => a + b,
      '−' => a - b,
      '×' => a * b,
      _ => a ~/ b,
    };
  }
  if (prompt.startsWith('How many?')) {
    return prompt.split('\n').last.runes.length;
  }
  return null;
}

void main() {
  test('every level makes fair puzzles with one right answer', () {
    final random = Random(1);
    for (final level in PuzzleLevel.values) {
      for (var i = 0; i < 400; i++) {
        final puzzle = BombPuzzles.make(level, random);
        expect(puzzle.options.toSet(), hasLength(4));
        expect(puzzle.prompt, isNotEmpty);
        for (final text in [puzzle.prompt, ...puzzle.options]) {
          expect(soundsRude(text), isFalse, reason: text);
        }
        final right = puzzle.options[puzzle.answer];
        final solved = _solve(puzzle.prompt);
        if (solved != null) {
          expect(right, '$solved', reason: puzzle.prompt);
          expect(solved, greaterThanOrEqualTo(0));
        }
        for (final option in puzzle.options) {
          if (int.tryParse(option) case final number?) {
            expect(number, greaterThanOrEqualTo(0), reason: puzzle.prompt);
          }
        }
      }
    }
  });

  test('easy puzzles stay small; harder ones get bigger', () {
    final random = Random(2);
    int biggest(PuzzleLevel level) {
      var most = 0;
      for (var i = 0; i < 300; i++) {
        final puzzle = BombPuzzles.make(level, random);
        final right = int.tryParse(puzzle.options[puzzle.answer]);
        if (right != null && right > most) most = right;
      }
      return most;
    }

    // Counting in tens can reach 72; sums stay at 20 or less.
    expect(biggest(PuzzleLevel.easy), lessThanOrEqualTo(80));
    expect(biggest(PuzzleLevel.hard), greaterThan(biggest(PuzzleLevel.easy)));
  });

  test('patterns continue the way they started', () {
    final random = Random(3);
    var seen = 0;
    for (var i = 0; i < 500; i++) {
      final puzzle = BombPuzzles.make(PuzzleLevel.easy, random);
      if (!puzzle.prompt.endsWith(', ?')) continue;
      seen++;
      final numbers = [
        for (final part in puzzle.prompt.split(', '))
          if (part != '?') int.parse(part),
      ];
      final step = numbers[1] - numbers[0];
      expect(puzzle.options[puzzle.answer], '${numbers.last + step}');
    }
    expect(seen, greaterThan(20));
  });

  test('odd one out: three from one group, the answer from another', () {
    final random = Random(4);
    String groupOf(String word) => BombPuzzles.groups.entries
        .firstWhere((entry) => entry.value.contains(word))
        .key;
    var seen = 0;
    for (var i = 0; i < 500; i++) {
      final puzzle = BombPuzzles.make(PuzzleLevel.easy, random);
      if (!puzzle.prompt.contains("doesn't belong")) continue;
      seen++;
      final odd = puzzle.options[puzzle.answer];
      final rest = [...puzzle.options]..remove(odd);
      expect(rest.map(groupOf).toSet(), hasLength(1));
      expect(groupOf(odd), isNot(groupOf(rest.first)));
    }
    expect(seen, greaterThan(20));
  });

  test('no word is in two odd-one-out groups or two opposite pairs', () {
    final grouped = [for (final words in BombPuzzles.groups.values) ...words];
    expect(grouped.toSet(), hasLength(grouped.length));
    final opposites = [
      for (final (a, b) in BombPuzzles.opposites) ...[a, b],
    ];
    expect(opposites.toSet(), hasLength(opposites.length));
  });

  test('opposites ask for the other word of a pair', () {
    final random = Random(5);
    final partner = {
      for (final (a, b) in BombPuzzles.opposites) ...{a: b, b: a},
    };
    var seen = 0;
    for (var i = 0; i < 500; i++) {
      final puzzle = BombPuzzles.make(PuzzleLevel.medium, random);
      final match = RegExp(r'^Opposite of (\w+)\?$').firstMatch(puzzle.prompt);
      if (match == null) continue;
      seen++;
      final word = partner.keys.firstWhere(
        (key) => key.toUpperCase() == match[1],
      );
      expect(puzzle.options[puzzle.answer], partner[word]);
      expect(puzzle.options, isNot(contains(word)));
    }
    expect(seen, greaterThan(20));
  });

  test('settings check their choices', () {
    expect(BombSettings().lives, 2);
    expect(BombSettings().level, PuzzleLevel.easy);
    expect(() => BombSettings(lives: 5), throwsArgumentError);
  });
}
