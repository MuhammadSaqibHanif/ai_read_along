import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along_example/languages_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/fake_host.dart';

void main() {
  testWidgets('reads each greeting with the voice of its language', (
    tester,
  ) async {
    final phone = FakeHost();
    final readAlong = AiReadAlong(host: phone);
    await tester.pumpWidget(
      MaterialApp(home: LanguagesPage(readAlong: readAlong)),
    );
    await tester.tap(find.bySemanticsLabel('Play'));
    for (final (_, tag, _, text) in LanguagesPage.greetings) {
      await tester.pump(const Duration(milliseconds: 200)); // the pause
      await tester.pump();
      expect(phone.spoken.last.text, text); // and not the name
      expect(phone.spoken.last.languageTag, tag);
      readAlong.onDone(phone.id);
      await tester.pump();
    }
    expect(phone.spoken, hasLength(10));
    expect(readAlong.state.value, ReadAlongState.completed);
  });
}
