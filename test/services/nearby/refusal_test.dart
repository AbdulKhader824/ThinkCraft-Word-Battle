import 'package:flutter_test/flutter_test.dart';
import 'package:thinkcraft_word_battle/services/nearby/refusal.dart';

void main() {
  group('what a host sends', () {
    test('a refusal carries the host version, and why when given', () {
      expect(
        Refusal.message(
          type: 'refused',
          hostVersion: 1,
          reason: 'x',
          why: Refusal.version,
        ),
        {'t': 'refused', 'reason': 'x', 'v': 1, 'why': 'version'},
      );
      expect(Refusal.message(type: 'refused', hostVersion: 1, reason: 'x'), {
        't': 'refused',
        'reason': 'x',
        'v': 1,
      });
    });

    test('an older guest is told to update', () {
      expect(
        Refusal.versionWords(hostVersion: 2, guestVersion: 1),
        Refusal.guestOlder,
      );
    });

    test('a newer guest is told the host must update', () {
      expect(
        Refusal.versionWords(hostVersion: 1, guestVersion: 2),
        Refusal.hostOlder,
      );
    });

    test('a guest that sends no version counts as older', () {
      expect(
        Refusal.versionWords(hostVersion: 1, guestVersion: null),
        Refusal.guestOlder,
      );
    });
  });

  group('what a guest shows', () {
    test('a newer host means this phone must update', () {
      final message = {'t': 'refused', 'why': 'version', 'v': 2};
      expect(Refusal.words(message, myVersion: 1), Refusal.guestOlder);
    });

    test('an older host means the host must update', () {
      final message = {'t': 'refused', 'why': 'version', 'v': 1};
      expect(Refusal.words(message, myVersion: 2), Refusal.hostOlder);
    });

    test('a host from before versions were sent is the older one', () {
      final message = {'t': 'refused', 'reason': Refusal.oldVersionWords};
      expect(Refusal.words(message, myVersion: 2), Refusal.hostOlder);
    });

    test('other refusals show the host words as they are', () {
      final old = {'t': 'refused', 'reason': 'That room is full.'};
      final current = {'t': 'refused', 'reason': 'That room is full.', 'v': 1};
      expect(Refusal.words(old, myVersion: 1), 'That room is full.');
      expect(Refusal.words(current, myVersion: 1), 'That room is full.');
    });

    test('a refusal with no words still says something', () {
      expect(Refusal.words({'t': 'refused'}, myVersion: 1), "Couldn't join.");
    });
  });
}
