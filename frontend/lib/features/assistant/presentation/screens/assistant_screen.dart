import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ChatMessage {
  const _ChatMessage(this.text, this.fromUser);
  final String text;
  final bool fromUser;

  Map<String, dynamic> toJson() => {'text': text, 'fromUser': fromUser};
  factory _ChatMessage.fromJson(Map<String, dynamic> json) =>
      _ChatMessage(json['text'] as String? ?? '', json['fromUser'] == true);
}

class _ChatSession {
  _ChatSession({required this.id, required this.title, List<_ChatMessage>? messages})
      : messages = messages ?? [];
  final String id;
  String title;
  final List<_ChatMessage> messages;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'messages': messages.map((message) => message.toJson()).toList(),
      };

  factory _ChatSession.fromJson(Map<String, dynamic> json) => _ChatSession(
        id: json['id'] as String? ?? DateTime.now().microsecondsSinceEpoch.toString(),
        title: json['title'] as String? ?? 'New chat',
        messages: (json['messages'] as List<dynamic>? ?? [])
            .whereType<Map>()
            .map((message) => _ChatMessage.fromJson(Map<String, dynamic>.from(message)))
            .toList(),
      );
}

class AssistantScreen extends StatefulWidget {
  const AssistantScreen({super.key});

  @override
  State<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends State<AssistantScreen> {
  static const _storageKey = 'jomin_assistant_chats_v1';
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  List<_ChatSession> _chats = [];
  String? _activeId;
  bool _loaded = false;
  bool _historyOpen = false;

  _ChatSession? get _active {
    for (final chat in _chats) {
      if (chat.id == _activeId) return chat;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadChats();
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadChats() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        _chats = (jsonDecode(raw) as List<dynamic>)
            .whereType<Map>()
            .map((item) => _ChatSession.fromJson(Map<String, dynamic>.from(item)))
            .take(3)
            .toList();
      } catch (_) {
        _chats = [];
      }
    }
    if (_chats.isEmpty) _createChat(save: false);
    _activeId = _chats.first.id;
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _saveChats() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_chats.map((chat) => chat.toJson()).toList()));
  }

  void _createChat({bool save = true}) {
    final chat = _ChatSession(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: 'New chat',
    );
    setState(() {
      _chats.insert(0, chat);
      if (_chats.length > 3) _chats = _chats.take(3).toList();
      _activeId = chat.id;
    });
    if (save) _saveChats();
  }

  void _selectChat(_ChatSession chat) {
    setState(() => _activeId = chat.id);
    Navigator.of(context).pop();
  }

  Future<void> _sendMessage([String? suggestion]) async {
    final text = (suggestion ?? _inputController.text).trim();
    final chat = _active;
    if (text.isEmpty || chat == null) return;
    _inputController.clear();
    setState(() {
      chat.messages.add(_ChatMessage(text, true));
      if (chat.title == 'New chat') {
        chat.title = text.length > 32 ? '${text.substring(0, 32)}…' : text;
      }
      chat.messages.add(const _ChatMessage(
        'The AI assistant is not connected yet. Once the backend is ready, I can help with JomIn events and questions.',
        false,
      ));
    });
    await _saveChats();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _openChatList() {
    setState(() => _historyOpen = !_historyOpen);
  }

  @override
  Widget build(BuildContext context) {
    final chat = _active;
    return Scaffold(
      appBar: AppBar(
        title: const Text('JomIn Assistant'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.maybePop(context)),
        actions: [
          IconButton(tooltip: 'New chat', onPressed: _loaded ? () => _createChat() : null, icon: const Icon(Icons.add_comment_outlined)),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Row(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeInOutCubic,
                width: _historyOpen ? (MediaQuery.sizeOf(context).width * .72).clamp(220.0, 320.0) : 0,
                child: ClipRect(child: _historyOpen ? _historySidebar() : const SizedBox.shrink()),
              ),
              GestureDetector(
                onTap: _openChatList,
                onHorizontalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 0 && !_historyOpen) _openChatList();
                  if ((details.primaryVelocity ?? 0) < 0 && _historyOpen) _openChatList();
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Material(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 36,
                      height: 38,
                      child: Icon(
                        _historyOpen ? Icons.chevron_left : Icons.chevron_right,
                        color: Theme.of(context).colorScheme.onPrimary,
                        size: 25,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(child: Column(children: [
              Expanded(
                child: chat == null || chat.messages.isEmpty
                    ? _welcome()
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                        itemCount: chat.messages.length,
                        itemBuilder: (context, index) {
                          final message = chat.messages[index];
                          return Align(
                            alignment: message.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .82),
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                              decoration: BoxDecoration(
                                color: message.fromUser
                                    ? Theme.of(context).colorScheme.primaryContainer
                                    : Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(message.text),
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: 'Ask JomIn Assistant',
                          filled: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: 'Send message',
                      onPressed: _sendMessage,
                      icon: const Icon(Icons.arrow_upward),
                    ),
                  ]),
                ),
              ),
            ]))]),
    );
  }

  Widget _historySidebar() => Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
              child: Row(children: [
                Expanded(child: Text('JomIn Assistant', style: Theme.of(context).textTheme.titleMedium)),
                IconButton(tooltip: 'Close sidebar', onPressed: _openChatList, icon: const Icon(Icons.menu_open)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: () => _createChat(), icon: const Icon(Icons.edit_square), label: const Text('New chat'),
              )),
            ),
            const Padding(padding: EdgeInsets.fromLTRB(14, 22, 12, 8), child: Text('Recent chats')),
            Expanded(child: ListView(children: [
              for (final chat in _chats)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.chat_bubble_outline, size: 19),
                  title: Text(chat.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  selected: chat.id == _activeId,
                  onTap: () => setState(() => _activeId = chat.id),
                ),
            ])),
            const Padding(padding: EdgeInsets.all(14), child: Text('Up to 3 recent chats are kept on this device.', style: TextStyle(color: Colors.grey))),
          ]),
        ),
      );

  Widget _welcome() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.auto_awesome, size: 42, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 14),
            Text('What can I help with?', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text('Ask about JomIn events, roles, or how to use the app.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 22),
            Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
              _SuggestionChip(label: 'Find an event this week', onTap: () => _sendMessage('Find an event this week')),
              _SuggestionChip(label: 'What are the user roles?', onTap: () => _sendMessage('What are the user roles?')),
            ]),
          ]),
        ),
      );
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ActionChip(label: Text(label), onPressed: onTap);
}


