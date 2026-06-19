import 'chat_message_type.dart';

class ChatMessage {
  final String id;
  final String conversationFp;
  final String senderFp;
  final String receiverFp;
  final ChatMessageType type;
  final String? text;
  final String? fileRef;
  final int timestamp;
  final MessageStatus status;

  const ChatMessage({
    required this.id,
    required this.conversationFp,
    required this.senderFp,
    required this.receiverFp,
    required this.type,
    this.text,
    this.fileRef,
    required this.timestamp,
    required this.status,
  });

  bool get isMine => senderFp != conversationFp;

  ChatMessage copyWith({
    MessageStatus? status,
    String? text,
    String? fileRef,
  }) {
    return ChatMessage(
      id: id,
      conversationFp: conversationFp,
      senderFp: senderFp,
      receiverFp: receiverFp,
      type: type,
      text: text ?? this.text,
      fileRef: fileRef ?? this.fileRef,
      timestamp: timestamp,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversationFp': conversationFp,
        'senderFp': senderFp,
        'receiverFp': receiverFp,
        'type': type.name,
        'text': text,
        'fileRef': fileRef,
        'timestamp': timestamp,
        'status': status.name,
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      conversationFp: json['conversationFp'] as String,
      senderFp: json['senderFp'] as String,
      receiverFp: json['receiverFp'] as String,
      type: ChatMessageType.fromString(json['type'] as String),
      text: json['text'] as String?,
      fileRef: json['fileRef'] as String?,
      timestamp: json['timestamp'] as int,
      status: MessageStatus.fromString(json['status'] as String),
    );
  }

  @override
  String toString() =>
      'ChatMessage(id=$id, type=$type, ts=$timestamp, status=$status)';

  @override
  bool operator ==(Object other) => other is ChatMessage && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
