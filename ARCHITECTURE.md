# AIMsg 项目架构文档

> 基于 LocalSend 改造的 QQ 风格局域网聊天工具（类似飞鸽传书）
> 版本：1.0.0 · 更新：2026/06/19

---

## 1. 项目简介

**AIMsg** 在 LocalSend（局域网文件传输工具）的代码基础上，叠加了一个仿 QQ 经典界面的局域网聊天应用。

- 启动后直接进入 QQ 风格三栏聊天主界面（左侧会话列表 + 中间聊天区 + 占位栏）
- 设备间通过 UDP 多播自动发现，HTTP 直连发送消息
- LocalSend 原有的文件传输能力保留，后续作为聊天内的"发文件"功能集成
- 目标平台：Windows 10/11 + Deepin 25

---

## 2. 技术栈

| 层 | 技术 |
|---|---|
| 框架 | Flutter 3.24.3 / Dart 3.5.3 |
| 状态管理 | Refena 2.1（NotifierProvider / Provider / Family） |
| 持久化 | 纯 Dart JSON 文件（非 SQLite，规避了网络依赖问题） |
| 网络 | `dart:io` 的 HttpServer + RawDatagramSocket + dio |
| 序列化 | 手写 `toJson`/`fromJson`（非 dart_mappable，规避 build_runner） |
| 桌面集成 | window_manager / tray_manager（沿用 LocalSend） |
| 构建 | Flutter + CMake（Windows）/ Flutter + GTK（Linux） |
| 安装包 | Inno Setup（Windows .exe 安装包） |

---

## 3. 目录结构

```
AI_QQ/
├── app/                              # Flutter 主工程（基于 LocalSend）
│   ├── lib/
│   │   ├── main.dart                 # 入口，home 指向 AiMsgEntryPage
│   │   ├── pages/chat/               # AIMsg UI（核心新增）
│   │   │   ├── aimsg_entry_page.dart       # 启动页：判定首次/已初始化
│   │   │   ├── welcome_page.dart          # 首次启动设昵称
│   │   │   ├── chat_root_page.dart        # 三栏主容器
│   │   │   ├── device_discovery_page.dart # 设备发现 + 手动加 IP
│   │   │   ├── settings/
│   │   │   │   └── aimsg_settings_page.dart
│   │   │   ├── theme/
│   │   │   │   └── aimsg_theme.dart        # QQ 蓝 #12B7F5 / 气泡色
│   │   │   └── widgets/
│   │   │       ├── sidebar_widget.dart       # 左 280px
│   │   │       ├── chat_pane_widget.dart     # 中间聊天区
│   │   │       ├── message_bubble.dart       # 绿/白气泡
│   │   │       ├── conversation_tile.dart    # 会话列表项
│   │   │       ├── avatar_widget.dart        # 渐变头像
│   │   │       ├── input_bar_widget.dart     # 输入栏
│   │   │       └── empty_pane_widget.dart    # 空占位
│   │   ├── model/chat/              # 数据模型（纯 Dart）
│   │   │   ├── chat_message.dart
│   │   │   ├── chat_message_type.dart   # ChatMessageType / MessageStatus 枚举
│   │   │   ├── contact.dart
│   │   │   └── conversation.dart
│   │   ├── provider/chat/           # Refena Provider
│   │   │   ├── chat_service_provider.dart  # chatDb/Service/Server/Multicast/Runtime Provider
│   │   │   └── db/
│   │   │       ├── chat_database.dart       # JSON 文件存储 CRUD
│   │   │       └── chat_db_provider.dart   # 初始化函数（不是 Provider）
│   │   ├── provider/network/        # AIMsg 网络
│   │   │   ├── chat_server.dart            # 独立 HttpServer，注册 4 个路由
│   │   │   └── chat_multicast_provider.dart # UDP 多播发现
│   │   └── service/chat/            # 业务逻辑
│   │       ├── chat_service.dart           # 发送/接收/回调
│   │       └── chat_bootstrap.dart         # 启动编排（DB+Service+Server+多播）
│   ├── build/windows/x64/runner/Release/   # Windows 构建产物
│   └── pubspec.yaml
├── common/                          # LocalSend 共享 DTO 包
│   └── lib/model/dto/
│       ├── chat_message_dto.dart          # ChatMessageDto / ChatAckDto
│       ├── chat_identity_dto.dart         # ChatIdentityDto
│       └── chat_notification_dto.dart     # UDP 通知 DTO + AiMsgProtocol 常量
├── third_party/
│   └── permission_handler_windows_noop/   # 替代 git 依赖（规避 TLS 问题）
├── scripts/
│   ├── compile_aimsg_inno.iss               # Inno Setup 脚本
│   └── build_linux_deepin.sh               # Deepin 25 打包脚本
└── dist/
    ├── AIMsg-Setup-1.0.0.exe                # Windows 安装包（13 MB）
    └── AIMsg-windows-x64.zip                # Windows 绿色版（16 MB）
```

---

## 4. 协议设计

**与 LocalSend 完全隔离，互不干扰：**

| 维度 | LocalSend | AIMsg |
|---|---|---|
| HTTP 端口 | 53317 | **53318** |
| 多播组 | 224.0.0.167 | **224.0.0.168** |
| 多播端口 | 53317 | **53318** |
| 路由前缀 | `/api/localsend/` | **`/api/aimsg/v2/`** |

### 4.1 HTTP 路由（注册在独立 HttpServer）

| 方法 | 路径 | 用途 |
|---|---|---|
| GET | `/api/aimsg/v2/info` | 返回本机身份 `{fingerprint, alias, deviceModel, port, aimsgVersion}` |
| POST | `/api/aimsg/v2/message` | 接收一条消息，返回 ack |
| GET | `/api/aimsg/v2/messages?from=&since=` | 拉取离线期间未送达消息（UDP 丢包兜底） |
| POST | `/api/aimsg/v2/ack` | 客户端确认收到 |

### 4.2 UDP 多播

- 每 3 秒向 `224.0.0.168:53318` 广播 `ChatNotificationDto`
- 内容：`{senderFp, senderAlias, port, timestamp}`
- 接收方收到后调用 `ChatService.onPeerSeen` 回调，写入/更新 `contacts` 表
- 与 LocalSend 的 `224.0.0.167` 完全隔离，互不可见

### 4.3 数据流

```
[发送] UI → ChatService.sendText()
       → 写 SQLite(sending)
       → dio.POST /api/aimsg/v2/message
       → 收到 ack → 更新 status=sent
       → 同时 UDP 多播通知对端"有新消息"

[接收] ChatServer._handleRequest()
       → tryDecodeMessage → 校验 receiverFp == 本机
       → ChatService.onIncoming(dto)
       → 写入 messages 表
       → ChatDatabase.changes stream → Refena rebuild → UI 刷新
```

---

## 5. 数据存储

**位置：** `<应用支持目录>/aimsg/aimsg.db`（纯 JSON 文件，原子写入）

**Schema：**
- `contacts`: `fingerprint PK, alias, customAlias, ip, port, avatarSeed, lastSeen, isBlocked`
- `conversations`: `fingerprint PK, lastMessageId, lastMessagePreview, lastMessageTs, unreadCount, pinned, avatarSeed, online`
- `messages`: `id PK UUID, conversationFp, senderFp, receiverFp, type, text, fileRef, timestamp, status`

**Refena 持久化键（写在 LocalSend 的 SharedPreferences 里）：**
- `ls_aimsg_fingerprint`（UUID，首次启动惰性生成）
- `ls_aimsg_alias`（WelcomePage 设置的昵称）
- `ls_aimsg_initialized`（bool，区分首次/老用户）

---

## 6. 启动流程

```
main()
  └─ preInit()                      # LocalSend 原有初始化（DB、设备信息、托盘）
  └─ runApp(RefenaScope → MaterialApp)
       └─ home: RouterinoHome → AiMsgEntryPage
            └─ initState:
                 ├─ postInit()      # 启动 LocalSend 的 server/multicast
                 └─ startAiMsgRuntime()  # 启动 AIMsg 的 DB/Service/Server/Multicast
            └─ build:
                 ├─ 正在启动 → Loading
                 ├─ 启动失败 → 错误提示
                 ├─ 未初始化 → WelcomePage（设昵称）
                 └─ 已初始化 → ChatRootPage（三栏主界面）
```

---

## 7. 启动选项

| 选项 | 当前状态 |
|---|---|
| D1=B | ✅ AIMsg 主导界面，LocalSend 文件传输能力作为底层保留 |
| D2=A | ✅ 仅 1 对 1 私聊（群聊未实现） |
| D3=A → 改 | ⚠️ 原计划 SQLite，实际改为 JSON 文件（规避网络依赖） |
| D4=B | ✅ 独立多播组 `224.0.0.168:53318` 与 LocalSend 隔离 |
| D5=B | ✅ 分阶段交付 |

---

## 8. 当前完成度

### ✅ 已完成

| 模块 | 说明 |
|---|---|
| **数据层** | 4 个数据模型 + JSON 存储 + 完整 CRUD（联系人/会话/消息） |
| **网络层** | 4 个 HTTP 路由 + UDP 多播双向通信 |
| **服务层** | ChatService 发送/接收/peer 发现回调 |
| **启动编排** | startAiMsgRuntime 一次性拉起所有服务并注入 Refena |
| **UI - 欢迎页** | 首次启动设昵称，可跳过使用默认值 |
| **UI - 主界面** | 三栏 QQ 风格（左 280px + 中间弹性 + 占位） |
| **UI - 气泡** | 自己绿 `#95EC69` / 对方白，带气泡尖角 |
| **UI - 头像** | 基于 fingerprint 哈希的渐变头像 |
| **UI - 会话项** | 头像 / 昵称 / 最后消息预览 / 时间 / 未读红点 |
| **UI - 设备发现** | 列表展示 + 手动输入 IP + 强制重新广播按钮 |
| **UI - 设置页** | 个人资料 / 外观 / 网络 / 通知 / 关于（占位） |
| **Windows 构建** | Release exe 已打包并通过 `/info` 接口验证 |
| **Windows 安装包** | Inno Setup 生成 `AIMsg-Setup-1.0.0.exe`（13 MB） |

### ⚠️ 部分完成 / 有缺陷

| 模块 | 状态 | 缺陷 |
|---|---|---|
| 消息拉取兜底 | 半成品 | `ChatServer._handleListMessages` 始终返回空数组，未读取 DB |
| Ack 机制 | 半成品 | 服务端记录日志，但发送方未做 ack 等待和重试 |
| 设置页 | 占位 UI | 主题/字体大小/通知开关都是静态展示，点击无响应 |
| 系统通知 | 未实现 | 收到新消息无系统通知、无托盘红点 |
| i18n | 未接入 | UI 全部硬编码中文，未走 slang 翻译 |

### ❌ 未完成

| 模块 | 说明 | 影响范围 |
|---|---|---|
| **文件消息传输** | 聊天输入框 📁 按钮点击只弹 SnackBar"文件传输集成将在阶段4实现"，未接入 LocalSend 的 `prepare-upload` / `upload` 二段式流程 | **核心功能缺失**，目前只能发文字 |
| **图片消息** | ChatMessageType 已有 `image` 枚举，但 UI 无缩略图渲染、无发送入口 | 只能发文字 |
| **消息重试** | 发送失败的消息无法重发 | 弱网下体验差 |
| **离线消息拉取** | `GET /messages` 接口已留，但 DB 查询和返回逻辑没写 | UDP 丢包时丢消息 |
| **群聊** | D2=A 明确只做 1 对 1，但产品规划层面待定 | 需求确认 |
| **历史搜索** | 侧边栏有搜索框，但只能搜联系人名/IP，不能搜消息内容 | 体验 |
| **消息撤回/删除** | 未实现 | 体验 |
| **emoji 选择器** | 输入栏 emoji 图标只是装饰，无面板 | 体验 |
| **托盘未读红点** | 未集成到 tray_manager | 体验 |
| **Deepin 25 打包** | 脚本已写（`scripts/build_linux_deepin.sh`），但未在 Linux 机器上验证产出 | 跨平台部署 |
| **跨平台联调** | Windows ↔ Windows / Windows ↔ Deepin 实测互通未做 | 验收 |
| **数据库迁移到 SQLite** | 原计划用 sqflite_common_ffi，因网络问题临时用 JSON；数据量大时有性能风险 | 长期维护 |

---

## 9. 文件传输集成待办（最关键的未完成项）

**目标：** 在聊天页点 📁 选文件 → 走 LocalSend 的 `prepare-upload` → 对端接收 → 在气泡里显示文件卡片。

**涉及文件：**

1. `app/lib/pages/chat/chat_root_page.dart`
   - `_pickFile(String fp)` 函数当前只弹 SnackBar（line 188）
   - 需改为：调起 `file_picker` → 把文件塞进 `selectedSendingFilesProvider` → 调 `send_provider` 的 `prepare-upload` 流程，目标 IP 为当前会话 contact

2. `app/lib/pages/chat/widgets/chat_pane_widget.dart`
   - 消息渲染需根据 `ChatMessageType.file / image` 渲染不同卡片
   - 文件卡片显示：文件名 / 大小 / 下载按钮（接收方）或 已发送状态（发送方）

3. `app/lib/model/chat/chat_message.dart`
   - `fileRef` 字段已定义但未使用
   - 需约定 `fileRef` 存什么（建议：LocalSend 的 upload token + 文件元信息 JSON）

4. `app/lib/provider/network/chat_server.dart`
   - `/messages` 接口需读取 DB 实际数据
   - 可选：加一个 `/api/aimsg/v2/file-meta?token=` 接口供对端查询

5. `app/lib/service/chat/chat_service.dart`
   - 加 `sendFile(fp, file)` 方法
   - 文件消息走 LocalSend 的 HTTP 上传成功后，再发一条 type=file 的 ChatMessage

**工作量预估：** 2-3 天

---

## 10. 构建与发布

### Windows 安装包

```bash
# 1. 构建 release（已在 flutter_sdk 打过 VS 2026 + v145 toolset 补丁）
cd app
flutter build windows --release

# 2. 用 Inno Setup 打包
cd ../scripts
"/c/Program Files (x86)/Inno Setup 6/ISCC.exe" compile_aimsg_inno.iss

# 产物：dist/AIMsg-Setup-1.0.0.exe
```

### Deepin 25 / Linux

在 Deepin 25 机器上：

```bash
bash scripts/build_linux_deepin.sh
# 产物：dist/AIMsg-linux-x64.tar.gz，可选 .deb（需装 flutter_distributor）
```

### Windows 环境补丁（一次性，已做）

- `flutter_sdk/flutter/packages/flutter_tools/lib/src/windows/visual_studio.dart`：加 `18 => 'Visual Studio 17 2022'` case（VS 2026 兼容）
- `flutter_sdk/flutter/packages/flutter_tools/lib/src/windows/build_windows.dart`：加 `-T v145` 参数
- `gal-2.3.0/windows/CMakeLists.txt`（pub cache 内）：加 `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS` 宏 + 链接 `windowsapp`
- `pubspec.yaml`：把 `permission_handler_windows` 从 git 改为 `path: ../third_party/...`（规避 TLS 问题）
- 系统：把 `~/.zcode/v2/acp-traffic-proxy/root-ca-cert.pem` 装到 Windows 根证书

详见 `memory/aimsg_build_environment.md`。

---

## 11. 关键决策记录

| # | 决策 | 理由 |
|---|---|---|
| 1 | AIMsg 用独立 HttpServer 而非复用 LocalSend 的 SimpleServer | 避开 isolate 通信复杂度，独立端口隔离风险 |
| 2 | 数据存储用 JSON 文件而非 SQLite | sqflite_common_ffi 因 TLS 网络问题装不上；JSON 已能满足聊天量 |
| 3 | 多播组用 224.0.0.168:53318 | 与 LocalSend 的 224.0.0.167 完全隔离 |
| 4 | 端口用 53318 而非 53317 | 53317 已被 LocalSend 的 HTTPS 服务占用 |
| 5 | UI 全用纯 Dart Widget 手写（无 XML/HTML） | Flutter 跨平台一致性 |
| 6 | 启动入口改 `AiMsgEntryPage` 而非直接改 `HomePage` | 保留 LocalSend 原有流程供未来切换或调试 |

---

## 12. 验收检查清单

**功能：**
- [x] 首次启动 → 欢迎页设昵称 → 进入主界面
- [x] AIMsg HTTP 服务 `/api/aimsg/v2/info` 可访问
- [x] UDP 多播在 224.0.0.168:53318 监听并发送
- [ ] 设备自动发现 + 列表实时刷新（代码已写，未实测）
- [ ] 文字消息收发（代码已写，未实测双机）
- [ ] 未读计数红点
- [ ] 在线/离线状态
- [ ] 文件消息收发（**未实现**）
- [ ] 图片消息收发（**未实现**）
- [ ] 系统通知 + 托盘红点（**未实现**）
- [ ] 历史消息持久化（重启不丢）
- [ ] 设置页实际生效（**当前为静态 UI**）

**跨平台：**
- [ ] Windows ↔ Windows 互通
- [ ] Windows ↔ Deepin 25 互通
- [ ] Deepin 25 ↔ Deepin 25 互通

**打包：**
- [x] Windows .exe 安装包可独立运行
- [x] Windows 绿色 zip 可解压运行
- [ ] Deepin 25 .deb 安装无报错

---

## 13. 后续路线图

**优先级 P0（必须）：**
1. 完成文件传输集成（详见第 9 节）
2. 双机实测文字消息收发
3. 离线消息拉取接口补全
4. Deepin 25 打包验证

**优先级 P1（重要）：**
5. 系统通知 + 托盘红点
6. 设置页功能落地（昵称修改已做，其他待做）
7. 数据迁移到 SQLite（当网络允许装 sqflite_common_ffi）
8. i18n 接入 slang

**优先级 P2（增强）：**
9. emoji 选择器
10. 消息撤回/删除
11. 消息内容搜索
12. 群聊（如产品决定支持）

---

*本文档由 Claude 基于 2026/06/19 代码状态编写，若架构有变动需同步更新。*
