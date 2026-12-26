import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'ai_service.dart';

/// One message on the screen.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    this.isFromUser = false,
    this.isComplete = true,
    this.hasFailed = false,
  });

  final int id;
  final String text; // the answers are Markdown
  final bool isFromUser;
  final bool isComplete; // false = more text is still arriving
  final bool hasFailed;

  ChatMessage copyWith({String? text, bool? isComplete, bool? hasFailed}) =>
      ChatMessage(
        id: id,
        text: text ?? this.text,
        isFromUser: isFromUser,
        isComplete: isComplete ?? this.isComplete,
        hasFailed: hasFailed ?? this.hasFailed,
      );
}

// ---------------------------------------------------------------- events

sealed class ChatEvent {
  const ChatEvent();
}

/// The user sends a question.
class ChatQuestionSent extends ChatEvent {
  const ChatQuestionSent(this.question);
  final String question;
}

/// The user wants to hear one answer.
class ChatListenPressed extends ChatEvent {
  const ChatListenPressed(this.messageId);
  final int messageId;
}

/// Turns the voice for new answers on or off.
class ChatVoiceToggled extends ChatEvent {
  const ChatVoiceToggled();
}

/// The phone cannot speak.
class ChatSpeechFailed extends ChatEvent {
  const ChatSpeechFailed(this.error);
  final SpeechException error;
}

// ----------------------------------------------------------------- state

class ChatState {
  const ChatState({
    this.messages = const [],
    this.isVoiceOn = true,
    this.readingId,
    this.speechError,
  });

  final List<ChatMessage> messages;
  final bool isVoiceOn; // read new answers aloud
  final int? readingId; // the message that the voice has now
  final SpeechException? speechError; // the last problem of the voice

  bool get isAnswering => messages.isNotEmpty && !messages.last.isComplete;

  // readingId can become null, so it is a function: () => null.
  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? isVoiceOn,
    int? Function()? readingId,
    SpeechException? speechError,
  }) => ChatState(
    messages: messages ?? this.messages,
    isVoiceOn: isVoiceOn ?? this.isVoiceOn,
    readingId: readingId == null ? this.readingId : readingId(),
    speechError: speechError ?? this.speechError,
  );
}

// ------------------------------------------------------------------ bloc

/// Sends questions to the AI, and gives the answers to the voice.
class ChatBloc extends Bloc<ChatEvent, ChatState> {
  /// The bloc owns [readAlong] and closes it.
  ChatBloc({required this.ai, required this.readAlong})
    : super(const ChatState()) {
    on<ChatQuestionSent>(_onQuestionSent);
    on<ChatListenPressed>(_onListenPressed);
    on<ChatVoiceToggled>(_onVoiceToggled);
    on<ChatSpeechFailed>(_onSpeechFailed);
  }

  final AiService ai;
  final AiReadAlong readAlong;

  Future<void> _onQuestionSent(
    ChatQuestionSent event,
    Emitter<ChatState> emit,
  ) async {
    final question = event.question.trim();
    if (question.isEmpty || state.isAnswering) return;

    final id = state.messages.length;
    var answer = ChatMessage(id: id + 1, text: '', isComplete: false);

    // The voice gets the same pieces as the screen. It has its own stream, so
    // the answer still arrives on the screen when the voice stops.
    final forVoice = StreamController<String>();
    if (state.isVoiceOn) {
      _read(readAlong.speakStream(forVoice.stream));
    } else {
      unawaited(readAlong.stop()); // it may still read an older answer
    }
    emit(
      state.copyWith(
        messages: [
          ...state.messages,
          ChatMessage(id: id, text: question, isFromUser: true),
          answer,
        ],
        readingId: () => state.isVoiceOn ? answer.id : null,
      ),
    );

    void show(ChatMessage message) {
      answer = message;
      // The answer that arrives is always the last message.
      emit(
        state.copyWith(
          messages: [...state.messages.take(state.messages.length - 1), answer],
        ),
      );
    }

    try {
      // onEach ends by itself when the user closes the page.
      await emit.onEach(
        ai.answer(question),
        onData: (piece) {
          if (forVoice.hasListener) forVoice.add(piece);
          show(answer.copyWith(text: answer.text + piece));
        },
      );
      show(answer.copyWith(isComplete: true));
    } catch (_) {
      show(answer.copyWith(isComplete: true, hasFailed: true));
    } finally {
      unawaited(forVoice.close());
    }
  }

  void _onListenPressed(ChatListenPressed event, Emitter<ChatState> emit) {
    final message = state.messages[event.messageId];
    _read(readAlong.speakMarkdown(message.text));
    emit(state.copyWith(readingId: () => message.id));
  }

  void _onVoiceToggled(ChatVoiceToggled event, Emitter<ChatState> emit) {
    final isOn = !state.isVoiceOn;
    if (!isOn) unawaited(readAlong.stop());
    emit(
      state.copyWith(
        isVoiceOn: isOn,
        readingId: isOn ? null : () => null, // no function = no change
      ),
    );
  }

  void _onSpeechFailed(ChatSpeechFailed event, Emitter<ChatState> emit) {
    emit(
      state.copyWith(
        speechError: event.error,
        // During a phone call the reading only waits, so the user can go on.
        readingId: readAlong.isPaused ? null : () => null,
      ),
    );
  }

  // Reading takes long, so we do not wait for it. We only want its error.
  void _read(Future<void> reading) => unawaited(
    reading.then(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (isClosed) return;
        if (error is SpeechException) {
          add(ChatSpeechFailed(error));
        } else {
          addError(error, stack);
        }
      },
    ),
  );

  @override
  Future<void> close() async {
    await readAlong.dispose(); // stops the voice
    return super.close();
  }
}
