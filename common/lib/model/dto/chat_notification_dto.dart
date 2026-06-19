import 'dart:convert';

/// Lightweight UDP payload broadcast on the AIMsg multicast group.
///
/// Receiving devices treat this as a hint to pull full messages via HTTP.
class ChatNotificationDto {
  final String senderFp;
  final String senderAlias;
  final int port;
  final int timestamp;

  const ChatNotificationDto({
    required this.senderFp,
    required this.senderAlias,
    required this.port,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'senderFp': senderFp,
        'senderAlias': senderAlias,
        'port': port,
        'timestamp': timestamp,
      };

  factory ChatNotificationDto.fromJson(Map<String, dynamic> json) {
    return ChatNotificationDto(
      senderFp: json['senderFp'] as String,
      senderAlias: json['senderAlias'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? 0,
      timestamp: (json['timestamp'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }

  String encode() => jsonEncode(toJson());

  static ChatNotificationDto decode(String raw) =>
      ChatNotificationDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Constants for the AIMsg protocol layer (kept separate from LocalSend's).
class AiMsgProtocol {
  static const String apiNamespace = '/api/aimsg/v2';
  static const String multicastGroup = '224.0.0.168';
  static const int multicastPort = 53318;
  static const String routeInfo = '$apiNamespace/info';
  static const String routeMessage = '$apiNamespace/message';
  static const String routeMessages = '$apiNamespace/messages';
  static const String routeAck = '$apiNamespace/ack';
}
