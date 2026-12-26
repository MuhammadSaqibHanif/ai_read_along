import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along_example/chat/ai_service.dart';
import 'package:ai_read_along_example/chat/chat_bloc.dart';
import 'package:ai_read_along_example/chat/chat_page.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../test/fake_host.dart';

// An AI that answers when the test says so.
class TestAi implements AiService {
  var chunks = StreamController<String>();

  @override
  Stream<String> answer(String question) {
    chunks = StreamController<String>();
    return chunks.stream;
  }
}

class PhoneWithoutVoices extends FakeHost {
  @override
  VoiceStatus get status => VoiceStatus.notSupported;

  @override
  Future<void> speak(SpeakRequest request) async =>
      throw PlatformException(code: 'language-not-supported');
}

void main() {
  late FakeHost phone;
  late TestAi ai;
  late AiReadAlong readAlong;
  late ChatBloc bloc;

  setUp(() => phone = FakeHost());

  // Made here and not in setUp, so the streams use the clock of the test.
  Future<void> show(WidgetTester tester) {
    ai = TestAi();
    readAlong = AiReadAlong(host: phone);
    bloc = ChatBloc(ai: ai, readAlong: readAlong);
    return tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(create: (_) => bloc, child: const ChatView()),
      ),
    );
  }

  Future<void> ask(WidgetTester tester, String question) async {
    await tester.enterText(find.byType(TextField), question);
    await tester.tap(find.byTooltip('Send'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400)); // it scrolls down
  }

  // The AI sends more text.
  Future<void> receive(WidgetTester tester, String text) async {
    ai.chunks.add(text);
    await tester.pump();
    await tester.pump();
  }

  Future<void> endAnswer(WidgetTester tester) async {
    unawaited(ai.chunks.close());
    await tester.pump();
    await tester.pump();
  }

  // The voice has read what we gave it.
  Future<void> finishSpeaking(WidgetTester tester) async {
    readAlong.onDone(phone.id);
    await tester.pump(const Duration(seconds: 1));
  }

  Finder shown(String text) => find.textContaining(text, findRichText: true);

  // How many words have the yellow highlight.
  int highlights(WidgetTester tester) {
    var count = 0;
    void look(InlineSpan span) {
      if (span.style?.backgroundColor == const Color(0xB3FFD54F)) count++;
      if (span is TextSpan) span.children?.forEach(look);
    }

    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      look(text.text);
    }
    return count;
  }

  testWidgets('the voice starts before the answer is complete', (tester) async {
    await show(tester);
    await ask(tester, 'Hi');
    await receive(tester, 'Hello Saqib. How ');

    expect(phone.texts, ['Hello Saqib.']);
    expect(shown('Hello Saqib.'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    readAlong.onWordRange(phone.id, 0, 5);
    await tester.pump();
    await tester.pump();
    expect(highlights(tester), 1);

    await receive(tester, 'are you?');
    await endAnswer(tester);
    await finishSpeaking(tester);
    expect(phone.texts, ['Hello Saqib.', 'How are you?']);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('the answer goes on when the voice is turned off', (
    tester,
  ) async {
    await show(tester);
    await ask(tester, 'Hi');
    await receive(tester, 'One is here. Two ');
    await tester.tap(find.byTooltip('Read new answers aloud'));
    await tester.pump();
    await receive(tester, 'is here. Three.');
    await endAnswer(tester);

    expect(phone.texts, ['One is here.']);
    expect(shown('One is here. Two is here. Three.'), findsOneWidget);
    expect(find.byType(ReadAlongPlayBar), findsNothing);
    expect(find.text('Listen'), findsOneWidget);
  });

  testWidgets('with the voice off, a new answer is not read', (tester) async {
    await show(tester);
    await tester.tap(find.byTooltip('Read new answers aloud'));
    await ask(tester, 'Hi');
    await receive(tester, 'Hello there.');
    await endAnswer(tester);

    expect(phone.texts, isEmpty);
    await tester.tap(find.text('Listen'));
    await tester.pump();
    expect(phone.texts, ['Hello there.']);
  });

  testWidgets('two equal answers do not both get the highlight', (
    tester,
  ) async {
    await show(tester);
    for (var i = 0; i < 2; i++) {
      await ask(tester, 'Hi');
      await receive(tester, 'Hello there.');
      await endAnswer(tester);
    }
    readAlong.onWordRange(phone.id, 0, 5);
    await tester.pump();
    await tester.pump();
    expect(shown('Hello there.'), findsNWidgets(2));
    expect(highlights(tester), 1);

    // The first answer again. Only one word has the highlight again.
    await tester.tap(find.text('Listen'));
    await tester.pump();
    await tester.pump();
    readAlong.onWordRange(phone.id, 6, 11);
    await tester.pump();
    await tester.pump();
    expect(bloc.state.readingId, 1);
    expect(highlights(tester), 1);
  });

  testWidgets('a broken connection keeps the text and shows it', (
    tester,
  ) async {
    await show(tester);
    await ask(tester, 'Hi');
    await receive(tester, 'Hello there. And');
    ai.chunks.addError(Exception('no internet'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('did not arrive'), findsOneWidget);
    expect(shown('Hello there.'), findsOneWidget);
    expect(bloc.state.isAnswering, isFalse); // the user can ask again
  });

  testWidgets('a missing voice shows the dialog, and the answer goes on', (
    tester,
  ) async {
    phone = PhoneWithoutVoices();
    await show(tester);
    await ask(tester, 'Hi');
    await receive(tester, 'Hello there. And ');
    await tester.pump(const Duration(seconds: 1)); // the dialog opens

    expect(bloc.state.speechError?.isVoiceMissing, isTrue);
    expect(shown('Voice is missing'), findsOneWidget); // the dialog

    await receive(tester, 'more.');
    await endAnswer(tester);
    expect(bloc.state.messages.last.text, 'Hello there. And more.');
  });

  testWidgets('closing the page stops the voice and the AI', (tester) async {
    await show(tester);
    await ask(tester, 'Hi');
    await receive(tester, 'Hello there. And');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    expect(phone.stops, greaterThan(0));
    expect(ai.chunks.hasListener, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the pretend AI answers every question of the welcome page', (
    tester,
  ) async {
    final answers = Future.wait([
      for (final question in FakeAiService.questions)
        const FakeAiService().answer(question).join(),
    ]);
    await tester.pump(const Duration(minutes: 1));
    for (final answer in await answers) {
      expect(answer, isNot(contains('only a demo')));
      expect(AiReadAlong.partsOf(answer), isNotEmpty);
    }
  });
}
