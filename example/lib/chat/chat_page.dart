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
    final colors = Theme.of(context).colorScheme;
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
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: ReadAlongPlayBar(
                      readAlong: bloc.readAlong,
                      color: colors.onPrimaryContainer,
                      onPlay: () => bloc.add(ChatListenPressed(id)),
                      onError: (error) => bloc.add(ChatSpeechFailed(error)),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _input,
                          textInputAction: TextInputAction.send,
                          onSubmitted: _send,
                          decoration: InputDecoration(
                            hintText: 'Ask something',
                            filled: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                            ),
                            border: OutlineInputBorder(
                              borderSide: BorderSide.none,
                              borderRadius: BorderRadius.circular(28),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        tooltip: 'Send',
                        icon: const Icon(Icons.arrow_upward),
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
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const _AiIcon(Icons.graphic_eq, radius: 36),
          const SizedBox(height: 16),
          Text(
            'Ask, and listen',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 24),
          for (final question in FakeAiService.questions)
            Card.filled(
              clipBehavior: Clip.antiAlias, // the tap color stays in the card
              child: ListTile(
                title: Text(question),
                trailing: const Icon(Icons.arrow_forward),
                onTap: () => onQuestion(question),
              ),
            ),
        ],
      ),
    ),
  );
}

/// The round picture of the AI.
class _AiIcon extends StatelessWidget {
  const _AiIcon(this.icon, {this.radius = 16});

  final IconData icon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primary,
      child: Icon(icon, size: radius * 1.2, color: colors.onPrimary),
    );
  }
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
        child: Container(
          margin: const EdgeInsetsDirectional.only(start: 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            message.text,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onPrimary,
            ),
          ),
        ),
      );
    }
    final bloc = context.read<ChatBloc>();
    final textStyle = theme.textTheme.bodyLarge?.copyWith(
      fontSize: 18,
      height: 1.5,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The picture shows sound waves while the voice reads this answer.
          if (isRead)
            ValueListenableBuilder(
              valueListenable: bloc.readAlong.state,
              builder: (_, state, _) => _AiIcon(
                state == ReadAlongState.speaking
                    ? Icons.graphic_eq
                    : Icons.auto_awesome,
              ),
            )
          else
            const _AiIcon(Icons.auto_awesome),
          const SizedBox(height: 12),
          if (isRead)
            // Without `markdown` it shows what the voice reads. So it also works
            // while the answer arrives.
            ReadAlongText(
              readAlong: bloc.readAlong,
              style: textStyle,
              onError: (error) => bloc.add(ChatSpeechFailed(error)),
            )
          else
            // Two answers can have the same text. Only the one that is read gets
            // the highlight, so it is off here.
            ReadAlongText(
              readAlong: bloc.readAlong,
              markdown: message.text,
              style: textStyle,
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
