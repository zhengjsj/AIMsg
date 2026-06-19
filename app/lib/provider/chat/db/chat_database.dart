import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../model/chat/chat_message.dart';
import '../../../model/chat/chat_message_type.dart';
import '../../../model/chat/contact.dart';
import '../../../model/chat/conversation.dart';

/// Pure-Dart JSON-file-backed implementation of [ChatDatabase].
///
/// The public API mirrors a typical SQLite-backed implementation so that the
/// storage layer can be swapped out later without touching call sites.
class ChatDatabase {
  final String _path;
  final StreamController<void> _changesController =
      StreamController<void>.broadcast();

  final Map<String, Contact> _contacts = {};
  final Map<String, Conversation> _conversations = {};
  final Map<String, ChatMessage> _messages = {};

  bool _loaded = false;
  // ignore: unused_field
  bool get isLoaded => _loaded;

  ChatDatabase._(this._path);

  Stream<void> get changes => _changesController.stream;

  static Future<ChatDatabase> open(String path) async {
    final db = ChatDatabase._(path);
    await db._load();
    return db;
  }

  Future<void> _load() async {
    final file = File(_path);
    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final json = jsonDecode(raw) as Map<String, dynamic>;
          final contacts = (json['contacts'] as List? ?? [])
              .map((e) => Contact.fromJson(e as Map<String, dynamic>));
          for (final c in contacts) {
            _contacts[c.fingerprint] = c;
          }
          final convs = (json['conversations'] as List? ?? [])
              .map((e) => Conversation.fromJson(e as Map<String, dynamic>));
          for (final c in convs) {
            _conversations[c.fingerprint] = c;
          }
          final msgs = (json['messages'] as List? ?? [])
              .map((e) => ChatMessage.fromJson(e as Map<String, dynamic>));
          for (final m in msgs) {
            _messages[m.id] = m;
          }
        }
      } catch (_) {
      }
    }
    _loaded = true;
  }

  Future<void> _persist() async {
    final file = File(_path);
    await file.parent.create(recursive: true);
    final data = {
      'schemaVersion': 1,
      'contacts': _contacts.values.map((c) => c.toJson()).toList(),
      'conversations': _conversations.values.map((c) => c.toJson()).toList(),
      'messages': _messages.values.map((m) => m.toJson()).toList(),
    };
    await file.writeAsString(jsonEncode(data));
  }

  void _notify() {
    if (!_changesController.isClosed) {
      _changesController.add(null);
    }
  }

  Future<void> close() async {
    await _persist();
    await _changesController.close();
  }

  Future<Contact> upsertContact(Contact c) async {
    _contacts[c.fingerprint] = c;
    await _persist();
    _notify();
    return c;
  }

  Future<List<Contact>> listContacts() async {
    final list = _contacts.values.toList()
      ..sort((a, b) => a.alias.compareTo(b.alias));
    return list;
  }

  Future<Contact?> getContact(String fingerprint) async {
    return _contacts[fingerprint];
  }

  Future<void> deleteContact(String fingerprint) async {
    _contacts.remove(fingerprint);
    _conversations.remove(fingerprint);
    _messages.removeWhere((_, m) => m.conversationFp == fingerprint);
    await _persist();
    _notify();
  }

  Future<Conversation> upsertConversation(Conversation c) async {
    final existing = _conversations[c.fingerprint];
    _conversations[c.fingerprint] = c.copyWith(
      unreadCount: c.unreadCount > 0 || existing == null
          ? c.unreadCount
          : existing.unreadCount,
      pinned: existing?.pinned ?? c.pinned,
    );
    await _persist();
    _notify();
    return c;
  }

  Future<List<Conversation>> listConversations() async {
    final list = _conversations.values.toList();
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final ats = a.lastMessageTs ?? 0;
      final bts = b.lastMessageTs ?? 0;
      return bts.compareTo(ats);
    });
    return list;
  }

  Future<Conversation?> getConversation(String fingerprint) async {
    return _conversations[fingerprint];
  }

  Future<void> deleteConversation(String fingerprint) async {
    _conversations.remove(fingerprint);
    _messages.removeWhere((_, m) => m.conversationFp == fingerprint);
    await _persist();
    _notify();
  }

  Future<ChatMessage> insertMessage(ChatMessage m) async {
    _messages[m.id] = m;

    final preview = _buildPreview(m);
    final existing = _conversations[m.conversationFp];
    _conversations[m.conversationFp] = Conversation(
      fingerprint: m.conversationFp,
      lastMessageId: m.id,
      lastMessagePreview: preview,
      lastMessageTs: m.timestamp,
      unreadCount: existing?.unreadCount ?? 0,
      pinned: existing?.pinned ?? false,
      avatarSeed: existing?.avatarSeed ?? 0,
    );
    await _persist();
    _notify();
    return m;
  }

  Future<void> updateMessageStatus(String id, MessageStatus status) async {
    final m = _messages[id];
    if (m == null) return;
    _messages[id] = m.copyWith(status: status);
    await _persist();
    _notify();
  }

  Future<void> deleteMessage(String id) async {
    _messages.remove(id);
    await _persist();
    _notify();
  }

  Future<List<ChatMessage>> listMessages(
    String convFp, {
    int? beforeTs,
    int limit = 50,
  }) async {
    var list = _messages.values
        .where((m) =>
            m.conversationFp == convFp &&
            (beforeTs == null || m.timestamp < beforeTs))
        .toList();
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    final sliced = list.take(limit).toList();
    return sliced.reversed.toList();
  }

  Future<List<ChatMessage>> listMessagesSince(
    String convFp,
    int sinceTs,
  ) async {
    final list = _messages.values
        .where((m) =>
            m.conversationFp == convFp && m.timestamp > sinceTs)
        .toList();
    list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return list;
  }

  Future<void> markRead(String convFp) async {
    final c = _conversations[convFp];
    if (c == null) return;
    _conversations[convFp] = c.copyWith(unreadCount: 0);
    await _persist();
    _notify();
  }

  Future<void> incrementUnread(String convFp) async {
    var c = _conversations[convFp];
    if (c == null) {
      c = Conversation(fingerprint: convFp, avatarSeed: 0);
      _conversations[convFp] = c;
    }
    _conversations[convFp] = c.copyWith(unreadCount: c.unreadCount + 1);
    await _persist();
    _notify();
  }

  Future<int> totalUnread() async {
    return _conversations.values.fold<int>(
      0,
      (sum, c) => sum + c.unreadCount,
    );
  }

  Future<ChatMessage?> getLastMessage(String convFp) async {
    final list = _messages.values
        .where((m) => m.conversationFp == convFp)
        .toList();
    if (list.isEmpty) return null;
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list.first;
  }

  Future<List<ChatMessage>> listFileMessages({
    bool sentOnly = false,
    bool receivedOnly = false,
  }) async {
    var list = _messages.values
        .where((m) =>
            (m.type == ChatMessageType.file || m.type == ChatMessageType.image))
        .toList();
    if (sentOnly) {
      list = list.where((m) => m.senderFp == m.conversationFp).toList();
    }
    if (receivedOnly) {
      list = list.where((m) => m.senderFp != m.conversationFp).toList();
    }
    list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return list;
  }

  String _buildPreview(ChatMessage m) {
    switch (m.type) {
      case ChatMessageType.text:
        return m.text ?? '';
      case ChatMessageType.image:
        return '[图片]';
      case ChatMessageType.file:
        return '[文件]';
      case ChatMessageType.system:
        return m.text ?? '[系统消息]';
    }
  }
}
