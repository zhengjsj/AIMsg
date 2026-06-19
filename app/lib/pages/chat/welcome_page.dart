import 'package:flutter/material.dart';
import 'package:localsend_app/pages/chat/theme/aimsg_theme.dart';

const _kAppLogo = 'assets/img/aimsg-logo.png';

class WelcomePage extends StatefulWidget {
  final String? initialAlias;
  final ValueChanged<String> onContinue;

  const WelcomePage({
    super.key,
    this.initialAlias,
    required this.onContinue,
  });

  @override
  State<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends State<WelcomePage> {
  late final TextEditingController _controller;
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialAlias ?? '');
    _controller.addListener(() {
      final has = _controller.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AiMsgColors.background,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AiMsgSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 96,
                  width: 96,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: [
                      BoxShadow(
                        color: AiMsgColors.primary.withOpacity(0.2),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Image.asset(
                      _kAppLogo,
                      width: 88,
                      height: 88,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: AiMsgSpacing.md),
                const Text(
                  'AIMsg',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AiMsgColors.primary,
                  ),
                ),
                const SizedBox(height: AiMsgSpacing.xs),
                const Text(
                  '局域网聊天工具',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AiMsgColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AiMsgSpacing.xl),
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      '设置你的昵称',
                      style: TextStyle(
                        fontSize: 12,
                        color: AiMsgColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLength: 20,
                  decoration: const InputDecoration(
                    hintText: '请输入你的昵称',
                  ),
                ),
                const SizedBox(height: AiMsgSpacing.lg),
                SizedBox(
                  height: 44,
                  child: ElevatedButton(
                    onPressed: _hasText
                        ? () => widget.onContinue(_controller.text.trim())
                        : null,
                    child: const Text('进入 AIMsg'),
                  ),
                ),
                const SizedBox(height: AiMsgSpacing.md),
                TextButton(
                  onPressed: () => widget.onContinue('AIMsg用户'),
                  child: const Text('跳过，使用默认昵称'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
