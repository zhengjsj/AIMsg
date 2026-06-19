import 'package:dio/dio.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';
import 'package:localsend_app/provider/network/chat_multicast_provider.dart';
import 'package:localsend_app/provider/network/chat_server.dart';
import 'package:localsend_app/service/chat/chat_service.dart';
import 'package:refena_flutter/refena_flutter.dart';

final chatDbProvider = Provider<ChatDatabase>((ref) {
  throw UnimplementedError('initializeChatDatabase() must be called first');
});

final chatServiceProvider =
    Provider<ChatService?>((ref) => null);

final chatServerProvider = Provider<ChatServer?>((ref) => null);

final chatMulticastProvider = Provider<ChatMulticast?>((ref) => null);

/// Holds runtime identity (self fingerprint, alias, port).
class ChatRuntime {
  final String fingerprint;
  final String alias;
  final int port;
  const ChatRuntime({
    required this.fingerprint,
    required this.alias,
    required this.port,
  });

  ChatRuntime copyWith({String? alias, int? port}) => ChatRuntime(
        fingerprint: fingerprint,
        alias: alias ?? this.alias,
        port: port ?? this.port,
      );
}

final chatRuntimeProvider = Provider<ChatRuntime?>((ref) => null);

/// Create the standard Dio used for AIMsg traffic.
Dio buildChatDio() {
  return Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 5),
    receiveTimeout: const Duration(seconds: 5),
    sendTimeout: const Duration(seconds: 5),
    validateStatus: (status) => status != null && status < 500,
  ));
}
