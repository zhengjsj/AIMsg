import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:common/model/dto/chat_message_dto.dart';
import 'package:common/model/dto/chat_notification_dto.dart';
import 'package:dio/dio.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/chat_message_type.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/model/chat/conversation.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';
import 'package:logging/logging.dart';
import 'package:uuid/uuid.dart';

export 'package:common/model/dto/chat_notification_dto.dart';

const _uuid = Uuid();
final _logger = Logger('ChatService');

/// Outcome of an outbound message attempt.
class SendResult {
  final ChatMessage message;
  final bool delivered;

  const SendResult({required this.message, required this.delivered});
}

class ChatService {
  ChatService({
    required ChatDatabase db,
    required Dio dio,
    required String selfFingerprint,
    required String selfAlias,
    required int selfPort,
  })  : _db = db,
        _dio = dio,
        _selfFp = selfFingerprint,
        _selfAlias = selfAlias,
        _selfPort = selfPort;

  final ChatDatabase _db;
  final Dio _dio;
  final String _selfFp;
  String _selfAlias;
  final int _selfPort;

  final StreamController<ChatMessage> _incomingController =
      StreamController<ChatMessage>.broadcast();

  /// Optional callback invoked when a peer is discovered via multicast.
  void Function(ChatNotificationDto dto, String ip)? onPeerSeen;

  Stream<ChatMessage> get incomingMessages => _incomingController.stream;

  void updateAlias(String alias) => _selfAlias = alias;

  String get selfFingerprint => _selfFp;
  String get selfAlias => _selfAlias;
  int get selfPort => _selfPort;

  Future<SendResult> sendText(String peerFp, String text) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final msg = ChatMessage(
      id: _uuid.v4(),
      conversationFp: peerFp,
      senderFp: _selfFp,
      receiverFp: peerFp,
      type: ChatMessageType.text,
      text: text,
      timestamp: ts,
      status: MessageStatus.sending,
    );
    await _db.insertMessage(msg);

    final contact = await _db.getContact(peerFp);
    if (contact == null) {
      _logger.warning('Cannot send: contact $peerFp not in DB');
      await _db.updateMessageStatus(msg.id, MessageStatus.failed);
      return SendResult(message: msg, delivered: false);
    }

    final dto = ChatMessageDto(
      id: msg.id,
      senderFp: _selfFp,
      senderAlias: _selfAlias,
      receiverFp: peerFp,
      timestamp: ts,
      type: ChatMessageTypeDto.text,
      text: text,
    );

    try {
      final url = _buildUrl(contact, AiMsgProtocol.routeMessage);
      final response = await _dio.post(
        url,
        data: dto.encode(),
        options: Options(
          headers: {'Content-Type': 'application/json'},
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      if (response.statusCode == 200) {
        await _db.updateMessageStatus(msg.id, MessageStatus.sent);
        return SendResult(message: msg, delivered: true);
      } else {
        await _db.updateMessageStatus(msg.id, MessageStatus.failed);
        return SendResult(message: msg, delivered: false);
      }
    } catch (e) {
      _logger.warning('Send message failed', e);
      await _db.updateMessageStatus(msg.id, MessageStatus.failed);
      return SendResult(message: msg, delivered: false);
    }
  }

  Future<SendResult> sendFile({
    required String peerFp,
    required String fileName,
    required int fileSize,
    required String filePath,
  }) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final fileRef = jsonEncode({'path': filePath, 'size': fileSize});
    final msg = ChatMessage(
      id: _uuid.v4(),
      conversationFp: peerFp,
      senderFp: _selfFp,
      receiverFp: peerFp,
      type: ChatMessageType.file,
      text: fileName,
      fileRef: fileRef,
      timestamp: ts,
      status: MessageStatus.sending,
    );
    await _db.insertMessage(msg);

    final contact = await _db.getContact(peerFp);
    if (contact == null) {
      _logger.warning('Cannot send file: contact $peerFp not in DB');
      await _db.updateMessageStatus(msg.id, MessageStatus.failed);
      return SendResult(message: msg, delivered: false);
    }

    final dto = ChatMessageDto(
      id: msg.id,
      senderFp: _selfFp,
      senderAlias: _selfAlias,
      receiverFp: peerFp,
      timestamp: ts,
      type: ChatMessageTypeDto.file,
      text: fileName,
      fileName: fileName,
      fileSize: fileSize,
      fileRef: msg.fileRef,
    );

    try {
      final url = _buildUrl(contact, AiMsgProtocol.routeMessage);
      final response = await _dio.post(
        url,
        data: dto.encode(),
        options: Options(
          headers: {'Content-Type': 'application/json'},
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      if (response.statusCode == 200) {
        await _db.updateMessageStatus(msg.id, MessageStatus.sent);
        return SendResult(message: msg, delivered: true);
      } else {
        await _db.updateMessageStatus(msg.id, MessageStatus.failed);
        return SendResult(message: msg, delivered: false);
      }
    } catch (e) {
      _logger.warning('Send file message failed', e);
      await _db.updateMessageStatus(msg.id, MessageStatus.failed);
      return SendResult(message: msg, delivered: false);
    }
  }

  Future<ChatMessage> onIncoming(ChatMessageDto dto) async {
    final peerFp = dto.senderFp;
    final contact = await _db.getContact(peerFp);
    final updatedContact = Contact(
      fingerprint: peerFp,
      alias: dto.senderAlias.isNotEmpty
          ? dto.senderAlias
          : (contact?.alias ?? 'Unknown'),
      customAlias: contact?.customAlias,
      ip: contact?.ip ?? '',
      port: contact?.port ?? _selfPort,
      deviceModel: contact?.deviceModel,
      avatarSeed: contact?.avatarSeed ?? peerFp.hashCode,
      lastSeen: DateTime.now().millisecondsSinceEpoch,
      isBlocked: contact?.isBlocked ?? false,
    );
    await _db.upsertContact(updatedContact);

    final conv = await _db.getConversation(peerFp);
    if (conv == null) {
      await _db.upsertConversation(Conversation(
        fingerprint: peerFp,
        avatarSeed: updatedContact.avatarSeed,
      ));
    }

    final msg = ChatMessage(
      id: dto.id,
      conversationFp: peerFp,
      senderFp: dto.senderFp,
      receiverFp: _selfFp,
      type: _dtoTypeToModel(dto.type),
      text: dto.text,
      fileRef: dto.fileRef,
      timestamp: dto.timestamp,
      status: MessageStatus.delivered,
    );
    await _db.insertMessage(msg);
    await _db.incrementUnread(peerFp);
    _incomingController.add(msg);
    return msg;
  }

  Future<List<ChatMessage>> pullMissed(String peerFp, Contact contact) async {
    final last = await _db.getLastMessage(peerFp);
    final sinceTs = last?.timestamp ?? 0;
    final url =
        '${_buildUrl(contact, AiMsgProtocol.routeMessages)}?since=$sinceTs&from=${Uri.encodeComponent(_selfFp)}';
    try {
      final response = await _dio.get<List<dynamic>>(
        url,
        options: Options(receiveTimeout: const Duration(seconds: 5)),
      );
      final body = response.data;
      if (body == null) return const [];
      final decoded = ChatMessageListDto.fromJson({'messages': body});
      final results = <ChatMessage>[];
      for (final dto in decoded.messages) {
        final msg = await onIncoming(dto);
        results.add(msg);
      }
      return results;
    } catch (e) {
      _logger.warning('Pull messages failed', e);
      return const [];
    }
  }

  String _buildUrl(Contact contact, String routePath) {
    final scheme = 'http';
    return '$scheme://${contact.ip}:${contact.port}$routePath';
  }

  ChatMessageType _dtoTypeToModel(ChatMessageTypeDto t) {
    switch (t) {
      case ChatMessageTypeDto.text:
        return ChatMessageType.text;
      case ChatMessageTypeDto.image:
        return ChatMessageType.image;
      case ChatMessageTypeDto.file:
        return ChatMessageType.file;
      case ChatMessageTypeDto.system:
        return ChatMessageType.system;
    }
  }

  void dispose() {
    _incomingController.close();
  }
}

/// Convenience: decode a string body into a ChatMessageDto, tolerating null.
ChatMessageDto? tryDecodeMessage(String body) {
  try {
    return ChatMessageDto.decode(body);
  } catch (_) {
    return null;
  }
}

/// Parse URL query `since` and `from` from an incoming request.
class MessagePullQuery {
  final int since;
  final String from;
  MessagePullQuery(this.since, this.from);
}

MessagePullQuery parsePullQuery(HttpRequest req) {
  final params = req.uri.queryParameters;
  final since = int.tryParse(params['since'] ?? '') ?? 0;
  final from = params['from'] ?? '';
  return MessagePullQuery(since, from);
}

/// Convenience wrapper for the JSON list response.
String encodeMessageList(List<ChatMessageDto> messages) {
  return jsonEncode({'messages': messages.map((m) => m.toJson()).toList()});
}
