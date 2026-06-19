import 'package:flutter_test/flutter_test.dart';
import 'package:localsend_app/model/chat/chat_message.dart';
import 'package:localsend_app/model/chat/chat_message_type.dart';
import 'package:localsend_app/model/chat/contact.dart';
import 'package:localsend_app/model/chat/conversation.dart';
import 'package:localsend_app/provider/chat/db/chat_database.dart';

void main() {
  late ChatDatabase db;
  late String path;

  setUp(() async {
    path =
        '/tmp/aimsg_test_${DateTime.now().microsecondsSinceEpoch}.db';
    db = await ChatDatabase.open(path);
  });

  tearDown(() async {
    await db.close();
  });

  test('upsert and read contact', () async {
    final c = Contact(
      fingerprint: 'fp-alice',
      alias: 'Alice',
      ip: '192.168.1.10',
      port: 53318,
      avatarSeed: 42,
      lastSeen: 1700000000000,
    );
    await db.upsertContact(c);
    final fetched = await db.getContact('fp-alice');
    expect(fetched, isNotNull);
    expect(fetched!.alias, 'Alice');
    expect(fetched.avatarSeed, 42);

    await db.upsertContact(c.copyWith(alias: 'Alice2'));
    final updated = await db.getContact('fp-alice');
    expect(updated!.alias, 'Alice2');
  });

  test('insert and list messages respects order and pagination', () async {
    const fp = 'fp-bob';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Bob',
      ip: '192.168.1.11',
      port: 53318,
      avatarSeed: 1,
      lastSeen: 0,
    ));
    await db.upsertConversation(Conversation(fingerprint: fp, avatarSeed: 1));

    for (var i = 0; i < 10; i++) {
      await db.insertMessage(ChatMessage(
        id: 'm$i',
        conversationFp: fp,
        senderFp: fp,
        receiverFp: 'fp-me',
        type: ChatMessageType.text,
        text: 'msg $i',
        timestamp: 1700000000000 + i * 1000,
        status: MessageStatus.delivered,
      ));
    }

    final firstPage = await db.listMessages(fp, limit: 3);
    expect(firstPage.length, 3);
    expect(firstPage.last.timestamp, 1700000000000 + 9 * 1000);

    final beforeTs = firstPage.first.timestamp;
    final secondPage = await db.listMessages(fp, beforeTs: beforeTs, limit: 3);
    expect(secondPage.length, 3);
    expect(secondPage.last.timestamp, lessThan(beforeTs));
  });

  test('updateMessageStatus persists status', () async {
    const fp = 'fp-carol';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Carol',
      ip: '192.168.1.12',
      port: 53318,
      avatarSeed: 2,
      lastSeen: 0,
    ));
    await db.upsertConversation(Conversation(fingerprint: fp, avatarSeed: 2));
    await db.insertMessage(ChatMessage(
      id: 'msg-x',
      conversationFp: fp,
      senderFp: 'fp-me',
      receiverFp: fp,
      type: ChatMessageType.text,
      text: 'hello',
      timestamp: 1700000000000,
      status: MessageStatus.sending,
    ));

    await db.updateMessageStatus('msg-x', MessageStatus.delivered);
    final msgs = await db.listMessages(fp);
    expect(msgs.single.status, MessageStatus.delivered);
  });

  test('markRead resets unread and totalUnread aggregates', () async {
    const fp = 'fp-dave';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Dave',
      ip: '192.168.1.13',
      port: 53318,
      avatarSeed: 3,
      lastSeen: 0,
    ));
    await db.upsertConversation(Conversation(fingerprint: fp, avatarSeed: 3));
    await db.incrementUnread(fp);
    await db.incrementUnread(fp);
    expect(await db.totalUnread(), 2);

    await db.markRead(fp);
    final conv = await db.getConversation(fp);
    expect(conv!.unreadCount, 0);
    expect(await db.totalUnread(), 0);
  });

  test('insertMessage updates conversation last message preview', () async {
    const fp = 'fp-eve';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Eve',
      ip: '192.168.1.14',
      port: 53318,
      avatarSeed: 4,
      lastSeen: 0,
    ));
    await db.upsertConversation(Conversation(fingerprint: fp, avatarSeed: 4));

    await db.insertMessage(ChatMessage(
      id: 'msg-y',
      conversationFp: fp,
      senderFp: fp,
      receiverFp: 'fp-me',
      type: ChatMessageType.text,
      text: 'preview text',
      timestamp: 1700000000000,
      status: MessageStatus.delivered,
    ));

    final conv = await db.getConversation(fp);
    expect(conv!.lastMessagePreview, 'preview text');
    expect(conv.lastMessageTs, 1700000000000);
  });

  test('changes stream emits on writes', () async {
    final events = <int>[];
    final sub = db.changes.listen((_) => events.add(events.length));

    const fp = 'fp-frank';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Frank',
      ip: '192.168.1.15',
      port: 53318,
      avatarSeed: 5,
      lastSeen: 0,
    ));

    await Future<void>.delayed(Duration.zero);
    expect(events, isNotEmpty);
    await sub.cancel();
  });

  test('listMessagesSince returns only newer messages', () async {
    const fp = 'fp-gina';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Gina',
      ip: '192.168.1.16',
      port: 53318,
      avatarSeed: 6,
      lastSeen: 0,
    ));
    await db.upsertConversation(Conversation(fingerprint: fp, avatarSeed: 6));

    await db.insertMessage(ChatMessage(
      id: 'old',
      conversationFp: fp,
      senderFp: fp,
      receiverFp: 'fp-me',
      type: ChatMessageType.text,
      text: 'old',
      timestamp: 1000,
      status: MessageStatus.delivered,
    ));
    await db.insertMessage(ChatMessage(
      id: 'new',
      conversationFp: fp,
      senderFp: fp,
      receiverFp: 'fp-me',
      type: ChatMessageType.text,
      text: 'new',
      timestamp: 2000,
      status: MessageStatus.delivered,
    ));

    final since = await db.listMessagesSince(fp, 1000);
    expect(since.length, 1);
    expect(since.single.id, 'new');
  });

  test('persistence reloads across instances', () async {
    const fp = 'fp-hank';
    await db.upsertContact(Contact(
      fingerprint: fp,
      alias: 'Hank',
      ip: '192.168.1.17',
      port: 53318,
      avatarSeed: 7,
      lastSeen: 0,
    ));
    await db.close();

    final db2 = await ChatDatabase.open(path);
    final fetched = await db2.getContact(fp);
    expect(fetched, isNotNull);
    expect(fetched!.alias, 'Hank');
    await db2.close();
  });
}
