import 'dart:convert';

enum ChatMessageTypeDto {
  text,
  image,
  file,
  system;

  static ChatMessageTypeDto fromString(String value) {
    return ChatMessageTypeDto.values.firstWhere(
      (v) => v.name == value,
      orElse: () => ChatMessageTypeDto.text,
    );
  }
}

/// Network payload for a single AIMsg chat message.
class ChatMessageDto {
  final String id;
  final String senderFp;
  final String senderAlias;
  final String receiverFp;
  final int timestamp;
  final ChatMessageTypeDto type;
  final String? text;
  final String? fileRef;
  final String? fileName;
  final int? fileSize;

  const ChatMessageDto({
    required this.id,
    required this.senderFp,
    required this.senderAlias,
    required this.receiverFp,
    required this.timestamp,
    required this.type,
    this.text,
    this.fileRef,
    this.fileName,
    this.fileSize,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'senderFp': senderFp,
        'senderAlias': senderAlias,
        'receiverFp': receiverFp,
        'timestamp': timestamp,
        'type': type.name,
        if (text != null) 'text': text,
        if (fileRef != null) 'fileRef': fileRef,
        if (fileName != null) 'fileName': fileName,
        if (fileSize != null) 'fileSize': fileSize,
      };

  factory ChatMessageDto.fromJson(Map<String, dynamic> json) {
    return ChatMessageDto(
      id: json['id'] as String,
      senderFp: json['senderFp'] as String,
      senderAlias: json['senderAlias'] as String? ?? '',
      receiverFp: json['receiverFp'] as String,
      timestamp: (json['timestamp'] as num).toInt(),
      type: ChatMessageTypeDto.fromString(json['type'] as String? ?? 'text'),
      text: json['text'] as String?,
      fileRef: json['fileRef'] as String?,
      fileName: json['fileName'] as String?,
      fileSize: json['fileSize'] as int?,
    );
  }

  String encode() => jsonEncode(toJson());

  static ChatMessageDto decode(String raw) =>
      ChatMessageDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Acknowledgement payload for a delivered message.
class ChatAckDto {
  final String messageId;
  final bool delivered;
  final int serverTimestamp;

  const ChatAckDto({
    required this.messageId,
    required this.delivered,
    required this.serverTimestamp,
  });

  Map<String, dynamic> toJson() => {
        'messageId': messageId,
        'delivered': delivered,
        'serverTimestamp': serverTimestamp,
      };

  factory ChatAckDto.fromJson(Map<String, dynamic> json) {
    return ChatAckDto(
      messageId: json['messageId'] as String,
      delivered: json['delivered'] as bool? ?? false,
      serverTimestamp: (json['serverTimestamp'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
    );
  }

  String encode() => jsonEncode(toJson());

  static ChatAckDto decode(String raw) =>
      ChatAckDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

/// Batch response for pull requests.
class ChatMessageListDto {
  final List<ChatMessageDto> messages;

  const ChatMessageListDto({required this.messages});

  Map<String, dynamic> toJson() => {
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory ChatMessageListDto.fromJson(Map<String, dynamic> json) {
    final list = (json['messages'] as List? ?? [])
        .map((e) => ChatMessageDto.fromJson(e as Map<String, dynamic>))
        .toList();
    return ChatMessageListDto(messages: list);
  }

  String encode() => jsonEncode(toJson());

  static ChatMessageListDto decode(String raw) =>
      ChatMessageListDto.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}
