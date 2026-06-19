class Conversation {
  final String fingerprint;
  final String? lastMessageId;
  final String? lastMessagePreview;
  final int? lastMessageTs;
  final int unreadCount;
  final bool pinned;
  final int avatarSeed;
  final bool online;

  const Conversation({
    required this.fingerprint,
    this.lastMessageId,
    this.lastMessagePreview,
    this.lastMessageTs,
    this.unreadCount = 0,
    this.pinned = false,
    required this.avatarSeed,
    this.online = false,
  });

  Conversation copyWith({
    String? lastMessageId,
    String? lastMessagePreview,
    int? lastMessageTs,
    int? unreadCount,
    bool? pinned,
    int? avatarSeed,
    bool? online,
  }) {
    return Conversation(
      fingerprint: fingerprint,
      lastMessageId: lastMessageId ?? this.lastMessageId,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageTs: lastMessageTs ?? this.lastMessageTs,
      unreadCount: unreadCount ?? this.unreadCount,
      pinned: pinned ?? this.pinned,
      avatarSeed: avatarSeed ?? this.avatarSeed,
      online: online ?? this.online,
    );
  }

  Map<String, dynamic> toJson() => {
        'fingerprint': fingerprint,
        'lastMessageId': lastMessageId,
        'lastMessagePreview': lastMessagePreview,
        'lastMessageTs': lastMessageTs,
        'unreadCount': unreadCount,
        'pinned': pinned,
        'avatarSeed': avatarSeed,
        'online': online,
      };

  factory Conversation.fromJson(Map<String, dynamic> json) {
    return Conversation(
      fingerprint: json['fingerprint'] as String,
      lastMessageId: json['lastMessageId'] as String?,
      lastMessagePreview: json['lastMessagePreview'] as String?,
      lastMessageTs: json['lastMessageTs'] as int?,
      unreadCount: json['unreadCount'] as int? ?? 0,
      pinned: json['pinned'] as bool? ?? false,
      avatarSeed: json['avatarSeed'] as int? ?? 0,
      online: json['online'] as bool? ?? false,
    );
  }

  @override
  String toString() =>
      'Conversation(fp=$fingerprint, unread=$unreadCount, online=$online)';

  @override
  bool operator ==(Object other) =>
      other is Conversation && other.fingerprint == fingerprint;

  @override
  int get hashCode => fingerprint.hashCode;
}
