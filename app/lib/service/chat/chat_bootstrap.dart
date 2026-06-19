import 'package:common/model/dto/chat_notification_dto.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:localsend_app/provider/chat/db/chat_db_provider.dart';
import 'package:localsend_app/provider/network/chat_multicast_provider.dart';
import 'package:localsend_app/provider/network/chat_server.dart';
import 'package:localsend_app/service/chat/chat_service.dart';
import 'package:refena_flutter/refena_flutter.dart';

/// Default port for AIMsg HTTP traffic. LocalSend uses 53317, so AIMsg uses 53318.
const int kAiMsgDefaultPort = 53318;

/// Starts all AIMsg runtime services (DB, service, HTTP server, multicast)
/// and overrides the corresponding Refena providers.
///
/// Call this from main() after LocalSend's own preInit completes.
Future<void> startAiMsgRuntime({
  required RefenaContainer container,
  required String selfFingerprint,
  required String selfAlias,
  int selfPort = kAiMsgDefaultPort,
}) async {
  final db = await initializeChatDatabase();
  final dio = buildChatDio();

  final service = ChatService(
    db: db,
    dio: dio,
    selfFingerprint: selfFingerprint,
    selfAlias: selfAlias,
    selfPort: selfPort,
  );

  final server = await ChatServer.start(
    service: service,
    selfFingerprint: selfFingerprint,
    selfAlias: selfAlias,
    port: selfPort,
    db: db,
  );

  final multicast = await ChatMulticast.start(
    service: service,
    selfFingerprint: selfFingerprint,
    selfAlias: selfAlias,
    port: selfPort,
  );

  // Set up service callback to upsert contact + dispatch UI updates.
  service.onPeerSeen = (dto, ip) async {
    final contact = await db.getContact(dto.senderFp);
    final updated = (contact ?? _placeholderContact(dto, ip)).copyWith(
      alias: dto.senderAlias.isNotEmpty
          ? dto.senderAlias
          : (contact?.alias ?? dto.senderAlias),
      ip: ip,
      port: dto.port,
      lastSeen: DateTime.now().millisecondsSinceEpoch,
    );
    await db.upsertContact(updated);
  };

  // Periodic re-broadcast so new devices find us.
  multicast.startPeriodicBroadcast();

  // Wire Refena providers so UI can read service/server/multicast.
  await container.set(chatDbProvider.overrideWithValue(db));
  await container.set(chatServiceProvider.overrideWithValue(service));
  await container.set(chatServerProvider.overrideWithValue(server));
  await container.set(chatMulticastProvider.overrideWithValue(multicast));
  await container.set(
    chatRuntimeProvider.overrideWithValue(
      ChatRuntime(
        fingerprint: selfFingerprint,
        alias: selfAlias,
        port: selfPort,
      ),
    ),
  );
}

Contact _placeholderContact(
  ChatNotificationDto dto,
  String ip,
) {
  return Contact(
    fingerprint: dto.senderFp,
    alias: dto.senderAlias,
    ip: ip,
    port: dto.port,
    avatarSeed: dto.senderFp.hashCode,
    lastSeen: DateTime.now().millisecondsSinceEpoch,
  );
}
