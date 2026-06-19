class Contact {
  final String fingerprint;
  final String alias;
  final String? customAlias;
  final String ip;
  final int port;
  final String? deviceModel;
  final int avatarSeed;
  final int lastSeen;
  final bool isBlocked;

  const Contact({
    required this.fingerprint,
    required this.alias,
    this.customAlias,
    required this.ip,
    required this.port,
    this.deviceModel,
    required this.avatarSeed,
    required this.lastSeen,
    this.isBlocked = false,
  });

  String get displayName =>
      customAlias != null && customAlias!.isNotEmpty ? customAlias! : alias;

  Contact copyWith({
    String? alias,
    String? customAlias,
    String? ip,
    int? port,
    String? deviceModel,
    int? avatarSeed,
    int? lastSeen,
    bool? isBlocked,
  }) {
    return Contact(
      fingerprint: fingerprint,
      alias: alias ?? this.alias,
      customAlias: customAlias ?? this.customAlias,
      ip: ip ?? this.ip,
      port: port ?? this.port,
      deviceModel: deviceModel ?? this.deviceModel,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      lastSeen: lastSeen ?? this.lastSeen,
      isBlocked: isBlocked ?? this.isBlocked,
    );
  }

  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'alias': alias,
        'customAlias': customAlias,
        'ip': ip,
        'port': port,
        'deviceModel': deviceModel,
        'avatarSeed': avatarSeed,
        'lastSeen': lastSeen,
        'isBlocked': isBlocked,
      };

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      fingerprint: json['fingerprint'] as String,
      alias: json['alias'] as String,
      customAlias: json['customAlias'] as String?,
      ip: json['ip'] as String,
      port: json['port'] as int,
      deviceModel: json['deviceModel'] as String?,
      avatarSeed: json['avatarSeed'] as int? ?? 0,
      lastSeen: json['lastSeen'] as int? ?? 0,
      isBlocked: json['isBlocked'] as bool? ?? false,
    );
  }

  @override
  String toString() =>
      'Contact(fp=$fingerprint, alias=$alias, ip=$ip:$port, seed=$avatarSeed)';

  @override
  bool operator ==(Object other) =>
      other is Contact && other.fingerprint == fingerprint;

  @override
  int get hashCode => fingerprint.hashCode;
}
