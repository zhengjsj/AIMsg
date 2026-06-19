import 'dart:convert';

/// AIMsg identity advertised by a device.
class ChatIdentityDto {
  final String fingerprint;
  final String alias;
  final String? deviceModel;
  final int port;
  final int aimsgVersion;

  const ChatIdentityDto({
    required this.fingerprint,
    required this.alias,
    this.deviceModel,
    required this.port,
    this.aimsgVersion = 1,
  });

  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'alias': alias,
        if (deviceModel != null) 'deviceModel': deviceModel,
        'port': port,
        'aimsgVersion': aimsgVersion,
      };

  factory ChatIdentityDto.fromJson(Map<String, dynamic> json) {
    return ChatIdentityDto(
      fingerprint: json['fingerprint'] as String,
      alias: json['alias'] as String,
      deviceModel: json['deviceModel'] as String?,
      port: (json['port'] as num?)?.toInt() ?? 0,
      aimsgVersion: (json['aimsgVersion'] as num?)?.toInt() ?? 1,
    );
  }

  String encode() => jsonEncode(toJson());

  static ChatIdentityDto decode(String raw) =>
      ChatIdentityDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
