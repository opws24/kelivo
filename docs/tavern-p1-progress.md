# Hearth（原 Kelivo）× 酒馆前端卡 P1 — 进度交接

更新：2026-10-25
分支：`feat/context-floor-v2`（本地提交，未推送）
应用名：**炉边 / Hearth**（2026-10-25 更名；applicationId `io.github.opws24.hearth`）

> 项目主记录见 [`docs/hearth-project-record.md`](hearth-project-record.md)；每版迭代记录见
> 主记录 §0.1；本文保留 P1 细节。
计划文件：`C:\Users\jwz\.claude\plans\swirling-wondering-castle.md`

已确认范围：**P1 = 前端卡 + 变量/MVU + 输入框上方的可收起面板**；不做脚本库、用户脚本事件/按钮、`generate`、完整 slash。平台优先 Android。**push 前必须询问用户。**

---

## 1. 已完成

### 1.1 基础数据层

- `ChatMessage.extras`（非 Hive 字段）打通 Drift `MessageRows.extras_json` 读写。
- `ChatService.updateMessageExtras(conversationId, messageId, extras)`。
- 新 entity kind `tavern_var`，备份/恢复校验已接入。
- `sqlite3` 固定 `3.5.2`（3.8.0 的 native hook 会下载 GitHub 二进制，本机失败）。
- `yaml`、`math_expressions` 已在依赖里；`pubspec.yaml` 新增 `assets/tavern/`。

### 1.2 变量 / MVU 核心

```
lib/core/tavern/
  tavern_settings.dart
  models/
    tavern_variable_scope.dart
    tavern_context.dart
    tavern_card.dart          # TavernCard + TavernCardExtractor
    tavern_floor.dart         # TavernFloor + TavernFloorMapper
  services/
    tavern_variable_path.dart
    tavern_variable_store.dart
    tavern_variable_snapshot.dart
    tavern_event_bus.dart
    tavern_mvu_parser.dart
    tavern_mvu_service.dart
    tavern_init_var_sources.dart
    tavern_html_builder.dart
    tavern_bridge.dart
  providers/
    tavern_panel_controller.dart
```

- 五作用域：global / character / preset / chat / message；message 变量随楼层向前回退。
- `TavernVariableSnapshot`：`get_*` 一行 JSON、`format_*` YAML、`_quoted`、剔除 `$` 键。
- MVU：`[InitVar]` 世界书条目 + 首楼 `<initvar>`、`_.set/insert/delete/add/move`、旧格式 `set|path=old→new|`。
- `applyToMessage` 只在有命令时写 extras；无命令的普通回复不写，避免膨胀。
- 每次命令应用后把 `stat_data` 镜像到 `display_data`，避免卡片读到旧快照。
- **MVU 解析会跳过包含 fenced HTML 卡的消息体**，避免把卡里的 `_.set(...)` 当命令。

### 1.3 提示词宏

- 预设和世界书都支持 `{{get/format_xxx_variable::path}}`。
- 世界书关键词仍用原始 content 匹配，只对插入副本做宏渲染。
- 变量宏不受预设 `dynamicMacros` 开关限制。
- 缓存提示已写进设置页：动态条目放 bottom/at-depth、预设块放 tail。

### 1.4 聊天管线接线

`HomeViewModel`：

- `onSendPairAppended` → `MESSAGE_SENT` + `GENERATION_STARTED`
- `onAssistantMessageFinished` → 先跑 MVU，再发 `MESSAGE_RECEIVED` + `GENERATION_ENDED`
- `onStreamError` / `cancelStreaming` → `GENERATION_STOPPED`
- `onMessagesChanged` → `MESSAGE_UPDATED`
- 会话切换 → `CHAT_CHANGED`
- MVU 受 `tavern.panel.enabled` + `tavern.mvu.enabled` 两个开关控制。
- `[InitVar]` 来源：当前助手激活世界书中 `name` 含 `[InitVar]` 的启用条目。

### 1.5 前端面板

- P1 只在 Android/iOS 显示；Windows/Linux 开关禁用（WebView 栈不同）。
- 一个会话一个常驻 WebView，位于输入框上方；可收起；无卡自动隐藏。
- 面板高度默认 240，clamp 120–480；`bottomContentPadding` 已加 `reservedHeight`。
- 多张卡时标题可下拉选择；默认跟随最新卡。
- 头部：刷新、变量、全屏、设置、收起/展开。
- 全屏页复用同一 controller；退出时 `reloadWebView()` 让主面板重新挂 bridge。
- 设置入口：**设置 → 酒馆前端**（面板隐藏时也能进入）。
- 首次启用有安全警告（任意 JS、可读当前对话、可联网）。
- 设置页：总开关、MVU 开关、面板高度、变量查看、清空当前聊天变量、运行日志、缓存提示。
- l10n：`app_en/zh/zh_Hans/zh_Hant.arb` 已加键并跑过 `flutter gen-l10n`。

### 1.6 WebView 运行时

- `assets/tavern/shim.js`：clean-room TavernHelper/Mvu/SillyTavern shim。
  - 同步读：`getVariables`、`getChatMessages`、`getLastMessageId`、`getCurrentMessageId`、`getCurrentCharacterName/Id`、`substitudeMacros`、`Mvu.getMvuData`。
  - 异步写：变量 replace、`setChatMessages`（文本/swipe/hidden）、`Mvu.replaceMvuData/parseMessage`。
  - 事件：`eventOn/Once/Emit/RemoveListener`。
  - `initializeGlobal` / `waitGlobalInitialized` / `errorCatched` / `getScriptId`。
  - `SillyTavern.getContext()` 最小只读对象。
- 内置库（未改上游，MIT）：jQuery 3.7.1、Lodash 4.17.21、Zod 3.23.8、Vue 3.5.13、Showdown 2.1.0、Toastr 2.1.4、js-yaml 4.1.0、SortableJS 1.15.2；清单见 `assets/tavern/LICENSES.md`。
- 状态在库和卡脚本之前注入；卡片 HTML 里的 `<head>` 后插入。
- 导航只允许 `about:` / `data:` / `blob:`，顶层跳转一律拦截。
- `triggerSlash` P1 只支持 `/hide`、`/unhide`；`createChatMessages` / `deleteChatMessages` 目前打日志不执行。
- `injectPrompts` 已存到 `conversation.extras['tavern.injections']`，但**还没接入生成流程**。

### 1.7 测试

- 新增：`test/core/tavern/` 下变量路径、快照、卡提取、楼层映射、MVU parser、MVU service、HTML builder；`st_macro_renderer_variable_test.dart`；`message_builder_worldbook_macro_test.dart`；`preset_regex_mapping_test.dart`（预设正则 + 楼层深度 + 抽卡）。
- 最近通过：
  - `flutter test test/core/tavern` → **31 passed**
  - `flutter test test/core/services/sillytavern test/features/home/services/message_builder_worldbook_macro_test.dart` → **35 passed**
- 针对 `lib/core/tavern lib/features/tavern lib/features/home lib/main.dart` 的 `dart analyze --fatal-infos`：**No issues found**。
- sherpa 移除后的 ASR/备份相关测试：**41 passed**
  （`asr_provider_test`、`asr_service_options_test`、`chat_input_bar_asr_test`、`business_settings_merger_test`、`backup_settings_validator_test`）。
- 全量 `dart analyze --fatal-infos lib test` 仍有 **既有**问题（`mcp_provider` 2 个 warning、`chat_api_helpers`/`openai_images` warning、`app_database.g.dart` deprecated info），与本次改动无关。
- 全量 `flutter test`：约 4,988 passed / 63 failed。已修掉其中 2 个与 `tavern_var` 新 entity 相关的真实失败（`business_settings_router_test`、`business_migration_engine_test`）；其余失败集中在 Windows 的 temp-dir 文件锁、路径分隔符（`/` vs `\`）、backup isolate/lease 计时，属于本机既有环境问题。

### 1.8 APK / M0 瘦身

- `flutter build apk --release --split-per-abi` 成功：
  - `app-arm64-v8a-release.apk`：**28.7MB**（瘦身前 35.9MB）
  - sha256：`7e2323858177b4c48ef6d9521bacb65037e6973be17a818a8c98cc0b2e787250`
  - 2026-10-26 晚最新包（含预设同步/诊断）：`b64d6a24…b2005f5`，见主记录 §12
  - 16KB zipalign 校验通过（`zipalign -c -P 16 4`）
  - `app-armeabi-v7a-release.apk`：28.9MB
  - `app-x86_64-release.apk`：29.4MB
- APK 内 cargokit `.so` 正常（arm64 含 `libsuper_native_extensions.so`、`libirondash_engine_context_native.so`）。
- APK 内含全部 `assets/tavern/*`；已无 sherpa。
- 已删 17 个无引用文件（约 1,660 行）：`more_page.dart`、`mcp_conversation_sheet.dart`、`selection_toolbar.dart`、`message_edit_page.dart`、`kelivo_fetch_inmemory.dart`、`mirror_catalog.dart`、`macos_window_position.dart`、4 个 desktop memory/profile pane、4 个 adaptive/responsive 组件、`chat_gradient_background_preview.dart`、`theme_provider.dart`。
  - 注意：`lib/shared/pages/webview_page.dart` **没有删**，它仍被 `message_more_sheet.dart` 使用。
- 已移除本地语音 sherpa/onnx：依赖、overrides、两个 service、模型下载 UI、相关测试；保留 system/cloud ASR。APK 省约 7MB。
- 尚未在真机安装（`adb devices` 为空）。

### 1.9 应用更名（2026-10-25）

- 显示名改为 **Hearth / 炉边 / 爐邊**：Android 启动器（`@string/app_name` + 简繁资源）、iOS `CFBundleDisplayName`、macOS/Windows/Linux 窗口标题，以及 l10n 中所有“本应用”语义的 Kelivo 文案。
- `applicationId` / iOS bundle id 改为 `io.github.opws24.hearth`；Android `namespace` 和 Kotlin 包名仍是 `com.psyche.kelivo`，避免搬动原生源码。
- **数据影响**：新包名会让 Android 把它当成新应用，旧 Kelivo 需先导出备份，再在 Hearth 里导入；签名未变。
- 有意保留的内部标识：Dart 包名 `Kelivo`、`KelivoIN` provider、`.kelivo-version` 等文件标记、`psyche.kelivo://` OAuth scheme、iOS App Group `group.psyche.kelivo`、上游 QQ 群名与赞助链接。

### 1.10 预设正则与选项卡交互（2026-10-26）

- 预设 JSON 里的 `extensions.regex_scripts` 现在会映射成 `AssistantRegex`，保留 `placement`、`markdownOnly/promptOnly` 和 `minDepth/maxDepth`。此前只映射角色卡正则，预设里把 `<SUOT>` 换成 HTML fence 的规则被丢掉，面板自然没有卡。
- 面板抽卡前按楼层深度套用 visual 正则（助手规则 + 预设规则）。`minDepth`/`maxDepth` 按“距离最新楼层”计算，和酒馆一致：最新楼保留选项卡，旧楼去掉选项。
- shim 注入隐藏的 `send_textarea` / `send_but`，并在 `SillyTavern.getContext()` 暴露 `generate()`；bridge 新增 `composer.send`，点选项会直接作为用户消息发送。`extensionSettings` 写入 localStorage，卡片里的“直接发送/仅填入”开关能记住。
- 已知限制：聊天正文仍显示模型原始的 `<SUOT>` 文本（没有在正文里隐藏卡片源）；“仅填入”模式只写隐藏 textarea，不会回填可见输入框。

### 1.11 预设解析同步与诊断（2026-10-26 晚）

- 真机反馈“还是没有前端”。用真实预设文件跑脚本验证：11 条正则 → 1 条视觉规则 →
  抽出「夏瑾 · 回应选项」卡，抽卡核心正常。
- 发现并修复两个运行时问题：
  - `PresetProvider` 懒加载，首帧刷新可能早于预设加载完成，且之后没有监听器重扫。
    现在 `_doRefresh` 先 `await presets.loaded`，并监听 Preset/Assistant 绑定变化。
  - 对话里残留失效的 `preset.id` 时，生成会回退到助手/全局预设，面板却返回 null。
    新增 `PresetBinding.resolveEffectivePresetId`，生成与面板共用同一套回退。
- 设置 → 酒馆前端新增诊断区：面板开关、当前对话、生效预设、预设正则（启用/视觉）、
  卡片数、最新回复是否含 `<SUOT>`/HTML 卡、上次扫描、最近错误、重新扫描。
- 日志每次扫描输出一行 `[refresh] ...`；无预设/无规则/无卡时追加原因。
- 重要：桌面 `工具\apk` 里 10 月 24 日的旧 `kelivo-1.2.6-tavern.apk`
  包名 `com.psyche.kelivo`、无面板代码；必须安装 `io.github.opws24.hearth` / 炉边。

---

## 2. 正在进行 / 待验证

1. **真机 E2E**：
   - 确认装的是 `io.github.opws24.hearth` / 炉边，不是旧 `com.psyche.kelivo` / Kelivo。
   - 打开设置 → 酒馆前端 → 启用（过安全警告），确认生效预设正确。
   - 看诊断区：面板已启用、预设正则 10/1、卡片数 > 0、最新回复含 `<SUOT>`。
   - 导入带 ` ```html ` 状态栏 + `[InitVar]` 世界书的角色卡。
   - 确认面板出现、状态栏渲染、变量可见；这份预设的旧楼层也会各有一张卡，属正常。
   - 模型输出 `<UpdateVariable>` 后数字变化。
   - 重启/切聊天后变量仍在。
   - 100+ 楼滚动确认只有一个 WebView、无明显卡顿。
2. **CDN 依赖卡**：示例卡 `_th_template/dist/角色卡示例/界面/状态栏/index.html` 直接 `import` 了 `testingcf.jsdelivr.net` 的 Pinia/async-wait-until。本机 curl 访问该域名失败；手机网络能否访问未验证。P1 不拦截 CDN，后续可考虑本地化 Pinia/async-wait-until 或资源拦截。
3. **`injectPrompts` 未接入生成**：只存不拼。
4. **编辑消息后的 MVU 级联**：P1 只重算该楼，不级联后续楼层。

---

## 3. 接下来按顺序

### P1-F 真机验收与修复

- 用真实前端卡跑 1.4 的 E2E；优先修 shim 缺的 API（按卡实际报错补）。
- 若卡依赖 CDN 模块，记录在设置页提示或 P2 做资源本地化。

### P1-G 收尾

- `injectPrompts` 在生成时拼到请求尾部（与预设 tail 一致，避免破坏前缀缓存）。
- 变量查看器支持编辑（现在只读）。
- 全量 `flutter test`：注意 Windows 上多个 temp-dir 测试会在 teardown 报
  `PathAccessException`（文件被占用），例如 `home_view_model_title_test`、
  `home_view_model_summary_test`、`chat_send_race_test`。这是本机既有的文件锁问题，
  不是本次逻辑失败；记录时区分。

### M0 瘦身（已完成）

- [x] `flutter build apk --split-per-abi`：arm64 **28.7MB**。
- [x] 删除 17 个无引用文件（`webview_page.dart` 仍被使用，保留）。
- [x] 移除 sherpa/onnx 及模型下载 UI；保留 system/cloud ASR。
- 后续若要继续压缩：去掉 workspace/terminal/proot、MCP、桌面端属于 M6。

### M6（P1 后，单独 lean 分支）

- 删 workspace/终端/skills、MCP/工具调用、桌面端。
- 不要和 P1 混提交，上游合并会更疼。

---

## 4. 环境与命令

- Flutter：`C:\Users\jwz\flutter\flutter\bin\flutter.bat`
- Dart：`C:\Users\jwz\flutter\flutter\bin\dart.bat`
- JDK：`C:\Users\jwz\tools\jdk\jdk-17.0.20.1+1`
- Android SDK：`C:\Users\jwz\android-sdk`
- Python3 垫片：`C:\Users\jwz\kelivo-pybin`
- 项目：`C:\Users\jwz\dev\kelivo`

构建 APK 前必须导出（Windows 风格）：

```bash
export JAVA_HOME='C:\Users\jwz\tools\jdk\jdk-17.0.20.1+1'
export ANDROID_HOME='C:\Users\jwz\android-sdk'
export ANDROID_SDK_ROOT='C:\Users\jwz\android-sdk'
export PATH="/c/Users/jwz/kelivo-pybin:$PATH"
```

常用：

```bash
flutter pub get
flutter gen-l10n
dart format lib test
dart analyze --fatal-infos lib test
flutter test
flutter test test/core/tavern
flutter build apk --release --target-platform android-arm64
unzip -l build/app/outputs/flutter-apk/app-release.apk | grep -E "super_native|irondash|assets/tavern"
```

---

## 5. 关键坑 / 约束

- **sqlite3 必须保持 3.5.2**；`flutter test/build` 会自动跑 pub get，若 lock 被重解析先查版本。
- `android/gradle.properties`、`linux/macos/windows` generated plugin 文件有本地改动（离线 gradle/行尾）；**不要盲目 `git checkout --`**。
- `analysis_options.yaml` 有本地改动（排除 platform 目录），未提交。
- **Cargokit 黑屏**：每次构建必须确认 `android/app/src/main/jniLibs/<abi>/` 有 `libsuper_native_extensions.so` 和 `libirondash_engine_context_native.so`；APK 内必须 6 个 `.so`。
- 卡检测要求 fenced `html/htm/rawhtml/raw_html` 且同时含 `<body...>` 与 `</body>`；未闭合 fence 不渲染。
- WebView 一个 controller 只能挂一个 `WebViewWidget`；全屏页退出靠 `reloadWebView()` 重新挂 bridge。
- `TavernPanelController` 首次在 HomePage build 时创建，初次 `refresh` 用 microtask 延后，避免 build 期间 notify。
- HomePage 对 `TavernPanelController` 的读取包在 try/catch 里，测试环境没有 provider 时退化为隐藏。
- MVU 只在面板启用 + MVU 开关打开时运行；关闭面板时聊天行为与旧版一致。
- 变量宏逐轮变化：放前缀会破坏 provider 前缀缓存。设置页已提示，不做隐式改位置。
- 不复制 JS-Slash-Runner 代码（PolyForm 非商业）；MVU 是 MIT，shim 为 clean-room。
- **push 前询问用户**；改动只本地提交。
- 用户偏好：缓存判断归用户；上游只挑模型适配，不跟编程向功能。

---

## 6. 当前 git 状态

本分支新增的关键提交：

```
89830219 feat(tavern): add the long-lived frontend card panel
dabb988b feat(tavern): feed MVU state and chat events from the home pipeline
c3de7f5a feat(tavern): add variables, MVU core and prompt macros
37874271 fix(tavern): refresh the panel when messages or swipes load
915390f3 feat(tavern): limit the frontend panel to mobile
2216eea0 fix(tavern): mirror stat_data into display_data after MVU updates
4a44fb60 test: cover the tavern variable entity kind in backup fixtures
1a761989 chore: remove local sherpa/onnx speech recognition
4df63601 chore: remove unused pages and helpers
66edae4e fix(tavern): avoid parsing card scripts as MVU commands
```

未提交（有意保留）：

```
analysis_options.yaml
android/gradle.properties
linux/macos/windows generated plugin files
tool/_dump_v4_ddl.dart
tool/create_v4_skeleton.dart
```

`tool/` 两个文件是调查用脚本，是否保留由用户决定。

---

## 7. 一句话状态

P1 的变量/MVU、宏、事件、WebView 面板、设置/变量/全屏 UI 都已实现并通过相关测试；M0 瘦身完成（删 17 个死文件、移除 sherpa/onnx），arm64 APK 降到 **28.7MB**，原生库和前端资源齐全；**下一步是真机 E2E**。