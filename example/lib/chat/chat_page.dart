import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'ai_service.dart';
import 'chat_bloc.dart';

/// A chat with an AI. The voice reads each answer while it arrives.
class ChatPage extends StatelessWidget {
  const ChatPage({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        ChatBloc(ai: const FakeAiService(), readAlong: AiReadAlong()),
    child: const ChatView(),
  );
}

class ChatView extends StatefulWidget {
  const ChatView({super.key});

  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  final _input = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send(String question) {
    final bloc = context.read<ChatBloc>();
    if (question.trim().isEmpty || bloc.state.isAnswering) return;
    bloc.add(ChatQuestionSent(question));
    _input.clear();
    FocusScope.of(context).unfocus();
  }

  // Shows the new question. After that, the text scrolls with the voice.
  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      unawaited(
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  Future<void> _showSpeechError(SpeechException error) async {
    if (error.isVoiceMissing) {
      // The package has a ready dialog for this.
      await showMissingVoiceDialog(
        context,
        readAlong: context.read<ChatBloc>().readAlong,
        languageTag: error.languageTag!,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('The voice does not work: ${error.message}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ChatBloc>();
    return MultiBlocListener(
      listeners: [
        BlocListener<ChatBloc, ChatState>(
          listenWhen: (old, now) => old.messages.length != now.messages.length,
          listener: (_, _) => _scrollToEnd(),
        ),
        BlocListener<ChatBloc, ChatState>(
          listenWhen: (old, now) => old.speechError != now.speechError,
          listener: (_, state) => _showSpeechError(state.speechError!),
        ),
      ],
      child: BlocBuilder<ChatBloc, ChatState>(
        builder: (context, state) => Scaffold(
          appBar: AppBar(
            title: const Text('AI chat'),
            actions: [
              IconButton(
                tooltip: 'Read new answers aloud',
                isSelected: state.isVoiceOn,
                icon: const Icon(Icons.volume_off),
                selectedIcon: const Icon(Icons.volume_up),
                onPressed: () => bloc.add(const ChatVoiceToggled()),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: state.messages.isEmpty
                      ? _Welcome(onQuestion: _send)
                      : ListView.builder(
                          controller: _scroll,
                          padding: const EdgeInsets.all(16),
                          itemCount: state.messages.length,
                          itemBuilder: (_, i) => _MessageView(
                            message: state.messages[i],
                            isRead: state.messages[i].id == state.readingId,
                          ),
                        ),
                ),
                if (state.readingId case final id?)
                  ReadAlongPlayBar(
                    readAlong: bloc.readAlong,
                    onPlay: () => bloc.add(ChatListenPressed(id)),
                    onError: (error) => bloc.add(ChatSpeechFailed(error)),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          decoration: const InputDecoration(
                            hintText: 'Ask something',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Send',
                        icon: const Icon(Icons.send),
                        onPressed: state.isAnswering
                            ? null
                            : () => _send(_input.text),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onQuestion});

  final void Function(String question) onQuestion;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Text('Ask a question, and listen to the answer.'),
          const SizedBox(height: 16),
          for (final question in FakeAiService.questions)
            ActionChip(
              label: Text(question),
              onPressed: () => onQuestion(question),
            ),
        ],
      ),
    ),
  );
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.message, required this.isRead});

  final ChatMessage message;
  final bool isRead; // the voice has this message now

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (message.isFromUser) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Card(
          color: theme.colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(message.text),
          ),
        ),
      );
    }
    final bloc = context.read<ChatBloc>();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isRead)
            // Without `markdown` it shows what the voice reads. So it also works
            // while the answer arrives.
            ReadAlongText(
              readAlong: bloc.readAlong,
              style: theme.textTheme.bodyLarge,
              onError: (error) => bloc.add(ChatSpeechFailed(error)),
            )
          else
            // Two answers can have the same text. Only the one that is read gets
            // the highlight, so it is off here.
            ReadAlongText(
              readAlong: bloc.readAlong,
              markdown: message.text,
              style: theme.textTheme.bodyLarge,
              wordStyle: const TextStyle(),
              sentenceStyle: const TextStyle(),
              autoScroll: false,
              tapToRead: false,
            ),
          if (!message.isComplete)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          if (message.hasFailed)
            Text(
              'The answer did not arrive. Please ask again.',
              style: TextStyle(color: theme.colorScheme.error),
            ),
          if (message.isComplete && message.text.isNotEmpty && !isRead)
            TextButton.icon(
              icon: const Icon(Icons.volume_up),
              label: const Text('Listen'),
              onPressed: () => bloc.add(ChatListenPressed(message.id)),
            ),
        ],
      ),
    );
  }
}
