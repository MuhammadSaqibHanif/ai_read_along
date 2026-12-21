import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default tags', () {
    const map = VoiceMap();
    expect(map.tagFor(Script.latin), 'en-US');
    expect(map.tagFor(Script.arabic), 'ar-SA');
    expect(map.tagFor(Script.other), 'en-US');
  });

  test('custom tags', () {
    const map = VoiceMap(latin: 'en-GB', arabic: 'ar-EG');
    expect(map.tagFor(Script.latin), 'en-GB');
    expect(map.tagFor(Script.arabic), 'ar-EG');
  });
}
