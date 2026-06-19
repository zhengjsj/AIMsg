import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'chat_database.dart';

/// Initialize the chat database at the platform's support directory.
///
/// Currently uses a pure-Dart JSON-backed implementation. Swap to sqflite later
/// by re-implementing [ChatDatabase] with the same public API.
Future<ChatDatabase> initializeChatDatabase() async {
  final Directory baseDir;
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    baseDir = await getApplicationSupportDirectory();
  } else {
    baseDir = await getApplicationDocumentsDirectory();
  }

  final dbDir = Directory(p.join(baseDir.path, 'aimsg'));
  if (!dbDir.existsSync()) {
    dbDir.createSync(recursive: true);
  }
  final dbPath = p.join(dbDir.path, 'aimsg.db');
  return ChatDatabase.open(dbPath);
}

String chatDbPathForBaseDir(String base) => p.join(base, 'aimsg', 'aimsg.db');
