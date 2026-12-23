import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const detector = ScriptDetector();

  // Test 1: an English letter is latin
  test('English letter is latin', () {
    // 'a'.runes.first = the number of the character 'a'
    expect(detector.ofRune('a'.runes.first), Script.latin);
  });

  // Test 2: 'م' letter is arabic
  test('"م" letter is arabic', () {
    // 'م'.runes.first = the number of the character 'م'
    expect(detector.ofRune('م'.runes.first), Script.arabic);
  });

  // Test 3: ' ', '7' and '.' these are other script
  test("' ', '7' and '.' these are other script", () {
    expect(detector.ofRune(' '.runes.first), Script.other);
    expect(detector.ofRune('7'.runes.first), Script.other);
    expect(detector.ofRune('.'.runes.first), Script.other);
  });

  // Test 4: Empty text gives isEmpty.
  test('Empty text gives isEmpty.', () {
    expect(detector.runs(''), isEmpty);
  });

  // Test 5: 'Hello there' gives one run: [(Script.latin, 'Hello there')].
  test("'Hello there' gives one run: [(Script.latin, 'Hello there')].", () {
    expect(detector.runs('Hello there'), [(Script.latin, 'Hello there')]);
  });

  //  Test 6: 'Say مرحبا now' gives 3 runs: latin 'Say ', arabic 'مرحبا ', latin 'now'.
  test(
    "'Say مرحبا now' gives 3 runs: latin 'Say ', arabic 'مرحبا ', latin 'now'.",
    () {
      expect(detector.runs('Say مرحبا now'), [
        (Script.latin, 'Say '),
        (Script.arabic, 'مرحبا '),
        (Script.latin, 'now'),
      ]);
    },
  );

  // Test 7: Urdu 'سلام' is one arabic run.
  test("Urdu 'سلام' is one arabic run.", () {
    expect(detector.runs('سلام'), [(Script.arabic, 'سلام')]);
  });

  test('a religious sign keeps the English voice', () {
    expect(detector.runs('The Prophet \uFDFA said this.'), [
      (Script.latin, 'The Prophet \uFDFA said this.'),
    ]);
  });
}
