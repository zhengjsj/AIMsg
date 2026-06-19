import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:common/model/dto/chat_identity_dto.dart';
import 'package:common/model/dto/chat_message_dto.dart';
import 'package:common/model/dto/chat_notification_dto.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/chat_message_type.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';
import 'package:localsend_app/service/chat/chat_service.dart';
import 'package:logging/logging.dart';

final _logger = Logger('ChatServer');

/// Independent HTTP server for AIMsg traffic.
///
/// Runs in the main isolate (no child isolate choreography needed),
/// listens on its own port and dispatches chat routes.
class ChatServer {
  ChatServer._({
    required HttpServer server,
    required ChatService service,
    required String selfFingerprint,
    required String selfAlias,
    required int port,
    required ChatDatabase db,
  })  : _server = server,
        _service = service,
        _selfFp = selfFingerprint,
        _selfAlias = selfAlias,
        _port = port,
        _db = db;

  final HttpServer _server;
  final ChatService _service;
  final ChatDatabase _db;
  String _selfFp;
  String _selfAlias;
  final int _port;

  static Future<ChatServer> start({
    required ChatService service,
    required String selfFingerprint,
    required String selfAlias,
    required int port,
    required ChatDatabase db,
  }) async {
    final server = await HttpServer.bind(
      InternetAddress.anyIPv4,
      port,
      v6Only: false,
    );
    final chatServer = ChatServer._(
      server: server,
      service: service,
      selfFingerprint: selfFingerprint,
      selfAlias: selfAlias,
      port: port,
      db: db,
    );
    chatServer._listen();
    _logger.info('AIMsg HTTP server listening on 0.0.0.0:$port');
    return chatServer;
  }

  void updateIdentity({String? alias, String? fingerprint}) {
    if (alias != null) _selfAlias = alias;
    if (fingerprint != null) _selfFp = fingerprint;
  }

  void _listen() {
    _server.listen(_handleRequest);
  }

  Future<void> _handleRequest(HttpRequest request) async {
    try {
      final path = request.uri.path;
      if (path == AiMsgProtocol.routeInfo && request.method == 'GET') {
        await _handleInfo(request);
        return;
      }
      if (path == AiMsgProtocol.routeMessage && request.method == 'POST') {
        await _handleMessage(request);
        return;
      }
      if (path == AiMsgProtocol.routeMessages && request.method == 'GET') {
        await _handleListMessages(request);
        return;
      }
      if (path == AiMsgProtocol.routeAck && request.method == 'POST') {
        await _handleAck(request);
        return;
      }
      request.response
        ..statusCode = HttpStatus.notFound
        ..write('Not Found');
      await request.response.close();
    } catch (e, st) {
      _logger.warning('Chat server error', e, st);
      try {
        request.response
          ..statusCode = HttpStatus.internalServerError
          ..write('Server Error');
        await request.response.close();
      } catch (_) {}
    }
  }

  Future<void> _handleInfo(HttpRequest request) async {
    final dto = ChatIdentityDto(
      fingerprint: _selfFp,
      alias: _selfAlias,
      port: _port,
      deviceModel: Platform.operatingSystem,
    );
    request.response
      ..statusCode = HttpStatus.ok
      ..headers.contentType = ContentType.json
      ..write(dto.encode());
    await request.response.close();
  }

  Future<void> _handleMessage(HttpRequest request) async {
    final body = await request.readAsString();
    final dto = tryDecodeMessage(body);
    if (dto == null) {
      await _respondJson(request, HttpStatus.badRequest,
          body: {'error': 'invalid payload'});
      return;
    }
    if (dto.receiverFp != _selfFp) {
      await _respondJson(
        request,
        HttpStatus.forbidden,
        body: {'error': 'wrong receiver'},
      );
      return;
    }

    await _service.onIncoming(dto);
    final ack = ChatAckDto(
      messageId: dto.id,
      delivered: true,
      serverTimestamp: DateTime.now().millisecondsSinceEpoch,
    );
    await _respondJson(request, HttpStatus.ok, body: ack.toJson());
  }

  Future<void> _handleListMessages(HttpRequest request) async {
    final query = parsePullQuery(request);
    if (query.from.isEmpty) {
      await _respondJson(request, HttpStatus.badRequest,
          body: {'error': 'missing from'});
      return;
    }
    _logger.info('Pull request from ${query.from} since ${query.since}');

    try {
      final messages = await _db.listMessagesSince(query.from, query.since);

      final dtos = messages.map((msg) {
        return ChatMessageDto(
          id: msg.id,
          senderFp: msg.senderFp,
          senderAlias: _selfAlias,
          receiverFp: msg.receiverFp,
          timestamp: msg.timestamp,
          type: _modelTypeToDto(msg.type),
          text: msg.text,
          fileName: msg.text,
          fileRef: msg.fileRef,
        );
      }).toList();

      final list = ChatMessageListDto(messages: dtos);
      await _respondJson(request, HttpStatus.ok, body: list.toJson());
    } catch (e) {
      _logger.warning('Failed to list messages for ${query.from}', e);
      await _respondJson(request, HttpStatus.internalServerError,
          body: {'error': 'failed to list messages'});
    }
  }

  ChatMessageTypeDto _modelTypeToDto(ChatMessageType type) {
    switch (type) {
      case ChatMessageType.text:
        return ChatMessageTypeDto.text;
      case ChatMessageType.image:
        return ChatMessageTypeDto.image;
      case ChatMessageType.file:
        return ChatMessageTypeDto.file;
      case ChatMessageType.system:
        return ChatMessageTypeDto.system;
    }
    return ChatMessageTypeDto.text;
  }

  Future<void> _handleAck(HttpRequest request) async {
    final body = await request.readAsString();
    try {
      final ack = ChatAckDto.decode(body);
      _logger.fine('Ack received for ${ack.messageId}');
    } catch (_) {}
    await _respondJson(request, HttpStatus.ok, body: {'ok': true});
  }

  Future<void> _respondJson(
    HttpRequest request,
    int status, {
    Map<String, dynamic>? body,
  }) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body ?? {}));
    await request.response.close();
  }

  Future<void> stop() async {
    await _server.close(force: true);
    _logger.info('AIMsg HTTP server stopped');
  }
}

extension on HttpRequest {
  Future<String> readAsString() async {
    final builder = StringBuffer();
    await for (final chunk in this) {
      builder.write(utf8.decode(chunk));
    }
    return builder.toString();
  }
}
