enum ChatMessageType {
  text,
  image,
  file,
  system;

  static ChatMessageType fromString(String value) {
    return ChatMessageType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ChatMessageType.text,
    );
  }
}

enum MessageStatus {
  sending,
  sent,
  delivered,
  failed;

  static MessageStatus fromString(String value) {
    return MessageStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MessageStatus.sending,
    );
  }
}
