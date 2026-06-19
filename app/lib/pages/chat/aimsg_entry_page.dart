import 'package:flutter/material.dart';
import 'package:localsend_app/config/init.dart';
import 'package:localsend_app/pages/chat/chat_root_page.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';
import 'package:localsend_app/pages/chat/welcome_page.dart';
import 'package:localsend_app/provider/chat/chat_service_provider.dart';
import 'package:localsend_app/provider/persistence_provider.dart';
import 'package:localsend_app/service/chat/chat_bootstrap.dart';
import 'package:refena_flutter/refena_flutter.dart';

const int _kAiMsgPort = kAiMsgDefaultPort;

/// Entry widget for the AIMsg experience.
///
/// On first run (no alias yet) shows [WelcomePage].
/// Otherwise boots the runtime and shows [ChatRootPage].
class AiMsgEntryPage extends StatefulWidget {
  const AiMsgEntryPage({super.key});

  @override
  State<AiMsgEntryPage> createState() => _AiMsgEntryPageState();
}

class _AiMsgEntryPageState extends State<AiMsgEntryPage> with Refena {
  bool _booting = true;
  String? _bootError;

  @override
  void initState() {
    super.initState();
    ensureRef((ref) async {
      try {
        // Boot the underlying LocalSend services (server, multicast, file cache).
        try {
          await postInit(context, ref, true);
        } catch (e, st) {
          debugPrint('LocalSend postInit failed (non-fatal): $e\n$st');
        }

        final persistence = ref.read(persistenceProvider);
        final fingerprint = persistence.getAiMsgFingerprint();
        final alias = persistence.getAiMsgAlias();
        final runtimeAlias = (alias != null && alias.isNotEmpty) ? alias : 'AIMsg用户';

        await startAiMsgRuntime(
          container: ref.container,
          selfFingerprint: fingerprint,
          selfAlias: runtimeAlias,
          selfPort: _kAiMsgPort,
        );

        if (mounted) {
          setState(() => _booting = false);
        }
      } catch (e, st) {
        debugPrint('AIMsg boot failed: $e\n$st');
        if (mounted) {
          setState(() {
            _booting = false;
            _bootError = e.toString();
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_booting) {
      return Scaffold(
        backgroundColor: AiMsgColors.background,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              CircularProgressIndicator(color: AiMsgColors.primary),
              SizedBox(height: AiMsgSpacing.md),
              Text(
                '正在启动 AIMsg...',
                style: TextStyle(color: AiMsgColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (_bootError != null) {
      return Scaffold(
        backgroundColor: AiMsgColors.background,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(AiMsgSpacing.xl),
            child: Text(
              '启动失败：$_bootError',
              textAlign: TextAlign.center,
              style: const TextStyle(color: AiMsgColors.textSecondary),
            ),
          ),
        ),
      );
    }

    final persistence = context.read(persistenceProvider);
    final alias = persistence.getAiMsgAlias();
    final fingerprint = persistence.getAiMsgFingerprint();

    if (alias == null || alias.isEmpty || !persistence.isAiMsgInitialized()) {
      return WelcomePage(
        initialAlias: alias,
        onContinue: (chosenAlias) async {
          await persistence.setAiMsgAlias(chosenAlias);
          await persistence.setAiMsgInitialized(true);
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => ChatRootPage(
                selfFingerprint: fingerprint,
                selfAlias: chosenAlias,
                selfPort: _kAiMsgPort,
              ),
            ),
          );
        },
      );
    }

    return ChatRootPage(
      selfFingerprint: fingerprint,
      selfAlias: alias,
      selfPort: _kAiMsgPort,
    );
  }
}
