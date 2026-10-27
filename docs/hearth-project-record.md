# Hearth 工程记录书（Kelivo 分支）

更新：2026-10-27
分支：`feat/context-floor-v2`（本地提交，未推送）
仓库：`C:\Users\jwz\dev\kelivo`
主 APK：`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`（另有一份在
`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-tavern-fix-2026-10-26-arm64.apk`）

> 这是本项目的**主记录**。更细的 P1 交接材料在
> [`docs/tavern-p1-progress.md`](tavern-p1-progress.md)，但日常恢复上下文先读本文。

---

## 0. 一分钟接手

- 这是 Kelivo 的个人分支，已改名 **Hearth / 炉边 / 爐邊**；Android 包名
  `io.github.opws24.hearth`，Dart 包名仍是 `Kelivo`。
- 已完成：酒馆前端卡 P1（变量/MVU/宏/面板/WebView/shim）、M0 瘦身、品牌更名、
  预设正则与选项卡发送修复、预设绑定/冷启动刷新修复、前端诊断面板。
- 已出包：arm64 28.7MB，sha256
  `b64d6a24fcb18f5b5b17f05dca9b746ca80d44e49e02a9231b31e9178b2005f5`。
- **装包提醒**：旧包 `com.psyche.kelivo` / 标签 `Kelivo`（桌面 `工具\apk` 里 10 月 24 日
  的 94MB 包）**根本没有前端面板代码**。必须安装 `io.github.opws24.hearth` / `炉边`。
- 尚未做：真机 E2E；聊天正文里的原始 `<SUOT>` 还没有隐藏；“仅填入”模式未回填输入框。
- 规矩：**push 前必须问用户**；缓存位置取舍归用户；不复制 JS-Slash-Runner 代码。

### 0.1 迭代日志（每完成一版追加一条）

> **约定**：每次完成一版可交付的迭代（功能或修复已出包），在本节**最上面**追加一条，
> 写清目标、改动、验证、产物、提交；未出包的中间过程不单独记。更早的历史见 §2。

#### 2026-10-26 晚 · 前端卡可诊断版

**目标**：真机反馈“还是没有前端”。先用真实预设验证抽卡核心，再修运行时链路，
并让“面板为什么不出现”可以直接在应用里看到。

**改动**：

- `PresetBinding.resolveEffectivePresetId`：生成与面板共用同一套预设回退；对话里残留
  失效的 `preset.id` 时，回退到助手预设，再回退到全局预设；空字符串仍表示明确禁用。
- `TavernPanelController`：
  - 扫描前 `await presets.loaded`，修掉冷启动时预设尚未加载、面板永久错过的问题；
  - 监听 `PresetProvider` / `AssistantProvider`，绑定或导入变化后自动重扫；
  - 每次扫描记录一行 `[refresh] messages=… preset=… rules=总/视觉 cards=… suot=… html=…`；
    无预设、无原始 JSON、无规则、无卡片时追加原因提示。
- 「设置 → 酒馆前端」新增诊断区：面板开关、当前对话、生效预设、预设正则（启用/视觉）、
  已识别卡片数、最新回复是否含 `<SUOT>` / HTML 卡、上次扫描、最近错误、重新扫描。
- 诊断文案新增 23 个 l10n 键 × 4 语言，并重新生成 `app_localizations*.dart`。

**验证**：

- 真实预设脚本：11 条 `regex_scripts` → 10 条启用 / 1 条视觉规则 → 抽出
  「夏瑾 · 回应选项」卡；证明正则映射、`$1` 展开、裸 fence 抽卡都正常。
- `flutter test`：tavern + 预设正则 + 预设绑定 **44 passed**；
  SillyTavern + preset + 世界书宏 **63 passed**。
- `dart analyze --fatal-infos`（改动目录）：**No issues found**。
- APK：包名/标签/11 个 tavern 资源/关键 `.so`/16KB zipalign 全部通过；
  AOT 含 `mapPresetRegexScripts`、`resolveEffectivePresetId`、`TavernDiagnostics`。

**产物**：

- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- 复制到 `C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-tavern-fix-2026-10-26-arm64.apk`
- 28.7MB，sha256 `b64d6a24fcb18f5b5b17f05dca9b746ca80d44e49e02a9231b31e9178b2005f5`

**提交**：`e49d551d fix(tavern): keep preset cards detectable`；
`28b1aca7 docs: record the panel diagnostics and new APK`。未 push。

**重要发现 / 待办**：桌面 `工具\apk` 里 10 月 24 日的 `kelivo-1.2.6-tavern.apk`
（`com.psyche.kelivo` / Kelivo）没有面板代码；必须装 `io.github.opws24.hearth` / 炉边。
真机验收时先看诊断区，卡片数为 0 按提示处理；详细步骤见 §15。

---

## 1. 项目身份与范围

### 1.1 身份

| 项 | 值 |
| --- | --- |
| 应用名 | Hearth（默认）/ 炉边（简中）/ 爐邊（繁中） |
| Android applicationId | `io.github.opws24.hearth` |
| Android namespace | `com.psyche.kelivo`（为了不搬 Kotlin 源码，未改） |
| Dart 包名 | `Kelivo`（`package:Kelivo/...` 未改） |
| 版本 | `1.2.6+73`（split-per-abi 生成的 arm64 versionCode 为 2073） |
| 上游 | `Chevey339/kelivo` |
| 个人 fork | `opws24/kelivo` |
| 主要平台 | Android（面板仅在 Android/iOS 显示） |

### 1.2 P1 范围（用户已确认）

做：

- 助手消息里的 ```html 前端卡渲染（状态栏、互动选项卡等）。
- 五作用域变量：global / character / preset / chat / message。
- MVU：`[InitVar]`、`<initvar>`、`<UpdateVariable>`、`_.set/insert/delete/add/move`、旧格式
  `set|path=old→new|`。
- 酒馆变量宏 `{{get_*_variable::path}}` / `{{format_*_variable::path}}` 进入预设与世界书。
- 输入框上方**一个常驻、可收起的面板**；全屏、变量查看、设置、日志。

不做（P1）：

- JS-Slash-Runner 的脚本库、用户脚本事件/按钮。
- 完整 `generate` / `generateRaw` / 完整 `triggerSlash`。
- 世界书/预设写入 API。
- 每条消息一个 WebView。

### 1.3 不可违背的约束

1. **push 前询问用户**；所有改动只做本地提交。
2. **提示词缓存取舍由用户决定**。变量宏放在前缀会逐轮破坏 provider 前缀缓存；设置页只提示，
   不隐式改变量宏的位置。
3. **不复制 JS-Slash-Runner 代码**（PolyForm NonCommercial 与 Kelivo 的 AGPL 不兼容）。
   shim 是 clean-room；MVU 是 MIT，按兼容核心自行实现。
4. 上游只挑模型适配，不跟编程向功能。
5. 不要盲目 `git checkout -- android/gradle.properties` 或 `linux/macos/windows` 的
   generated plugin 文件，里面有本机离线构建配置。
6. `sqlite3` 固定 **3.5.2**，不要被 pub 重解析到 3.8.x（本机会去 GitHub 下 native 二进制并失败）。

---

## 2. 里程碑时间线

| 阶段 | 做了什么 | 结果 |
| --- | --- | --- |
| M0 | 删 17 个无引用文件；移除本地 sherpa/onnx 语音 | arm64 APK 35.9MB → 28.7MB |
| P1-1 | `ChatMessage.extras` 打通 Drift；变量 entity kind `tavern_var` | message/chat/global 等变量可持久化、可备份 |
| P1-2 | 变量路径、五作用域 store、快照、MVU parser/service、InitVar 来源 | MVU 可逐楼更新并在重启后保留 |
| P1-3 | 预设/世界书变量宏；世界书命中用原始内容、只渲染插入副本 | `{{format_message_variable::stat_data}}` 可用 |
| P1-4 | 聊天管线事件：发送/完成/停止/更新/切会话 | 面板与 MVU 能跟随聊天状态 |
| P1-5 | 面板 + 常驻 WebView + 内置库 + shim + JS bridge | 前端卡能渲染、读写变量 |
| P1-6 | 设置页、变量查看、全屏、日志、l10n、安全检查 | 功能可配置；默认关闭 |
| P1-7 | 测试、analyze、APK 校验 | 31 个 tavern 测试通过；APK 可分发 |
| 品牌 | Kelivo → Hearth/炉边；applicationId / bundle id 更换 | 显示名与包名全部切换；旧数据需导出导入 |
| 修复 | 预设 `extensions.regex_scripts` 接入；选项卡点击可发送 | `<SUOT>` 预设卡能在面板出现并直接发送选项 |

---

## 3. 架构总览

### 3.1 两条主链路

```
【聊天/生成链路】
HomePage / HomeViewModel
  ├─ 发送、流式完成、停止、消息变更
  ├─ TavernEventBus → WebView 事件
  ├─ TavernMvuService.applyToMessage → message.extras
  └─ MessageGenerationService
        ├─ TavernVariableSnapshot（变量快照）
        ├─ StMacroRenderer（get/format 宏）
        ├─ 世界书插入副本渲染
        └─ API 请求

【前端卡链路】
ChatService（raw messages + versionSelections）
  → TavernPanelController._doRefresh
      ├─ assistant.regexRules + preset.regexScripts（visual、带楼层深度）
      ├─ TavernCardExtractor（fenced html / 裸 fence + <body>）
      ├─ TavernMvuService 回填
      ├─ TavernVariableStore.snapshot
      └─ TavernHtmlBuilder
            ├─ window.__TH_STATE__
            ├─ 内置 JS 库
            ├─ shim.js
            └─ 卡片 HTML
  → WebView（一个会话一个）
      ↕ JS channel TavernBridge
      ├─ 同步读：shim 直接读 __TH_STATE__
      └─ 异步写：Dart 回调 → ChatService / MVU / 发消息
```

### 3.2 关键设计

- **一个会话一个 WebView**，放在输入框上方；不做每条消息一个 Chromium 实例（内存）。
- **同步读 / 异步写**：卡片初始化时 `getVariables`、`getChatMessages` 必须同步可用，所以状态
  快照在库与卡脚本之前注入；写操作走 bridge。
- **MVU 用 Dart 原生核心**，不在 WebView 里执行上游 MVU bundle。
- **变量不建大表**：message 用 `MessageRows.extras_json`；chat 用 `Conversation.extras`；
  global/character/preset 用 `extension_entity_rows` 的 `tavern_var`。
- **卡提取前套用 visual 正则**：和酒馆一样，预设可以把纯文本换成 HTML fence；面板抽取的
  不是原始消息，而是“显示后的消息”。

---

## 4. 数据与持久化

### 4.1 ChatMessage.extras

- `ChatMessage` 增加 `Map<String, dynamic> extras`（非 Hive 字段）。
- Drift 表 `MessageRows.extras_json` 已有列；`ChatDatabaseRepository` 读写时
  `jsonDecode/jsonEncode`。
- `ChatService.updateMessageExtras(conversationId, messageId, extras)` 更新缓存 + DB。
- 备份/同步自然带上 message 变量、hidden 标记等。

### 4.2 变量作用域

| 作用域 | 存储位置 | key |
| --- | --- | --- |
| message | `ChatMessage.extras['tavern.variables']` | 当前楼层；空则向前回退 |
| chat | `Conversation.extras['tavern.variables']` | 当前会话 |
| global | `extension_entity_rows` kind `tavern_var` | `global` |
| character | 同上 | `character:<assistantId>` |
| preset | 同上 | `preset:<presetId>` |

- `ExtensionEntityStore.kindTavernVariable = 'tavern_var'`。
- `BusinessEntityKind.tavernVariable(sourceKey: 'tavern_variables_v1', ...)` 已接入
  business settings router / migration / backup 校验。
- message 变量随楼层向前回退，实现 MVU 的“状态延续”。

### 4.3 MVU 数据

- 每楼 `extras['tavern.variables']` 存 `stat_data`（以及保留的 `display_data`）。
- `applyToMessage` 只在消息里真的有命令时写 extras，避免普通回复膨胀。
- 每次命令应用后把 `stat_data` 镜像到 `display_data`，防止卡片读到旧快照。
- `[InitVar]` 来源：当前助手激活世界书中 `name` 含 `[InitVar]` 的启用条目；再加首楼
  `<initvar>`，按 MVU 规则覆盖。

---

## 5. 变量 / MVU / 宏语义

### 5.1 路径与快照

- 路径支持 `a.b[0].c`；读写走 `TavernVariablePath`。
- `TavernVariableSnapshot` 在生成前构建，包含四张作用域表 + 最新楼层变量 + 每楼变量映射。
- 格式化：
  - `get_*`：标量转字符串，对象/数组一行 JSON。
  - `format_*`：YAML 块。
  - `_quoted`：字符串强制双引号。
  - 递归剔除 `$` 开头的键（MVU 元数据）。

### 5.2 提示词宏

- 预设与世界观都支持 `{{get/format_xxx_variable::path}}`。
- 世界书关键词扫描使用**原始 content**；只对最终插入的副本渲染宏，避免宏替换影响命中。
- 变量宏不受预设 `dynamicMacros` 开关限制（它们是 TavernHelper 宏，不是酒馆动态宏）。
- 缓存提示已写在设置页：动态条目放 bottom/at-depth，预设块放 tail。

### 5.3 MVU 命令

- 提取 `<UpdateVariable>...</UpdateVariable>`（大小写不敏感）。
- 支持 `_.set('path', value)` / `_.set('path', old, new)`、`_.insert`、`_.delete`、`_.add`、
  `_.move`；旧格式 `set|path=old→new|(reason)`。
- 值解析：数字/布尔/字符串/对象/数组；简单四则运算用 `math_expressions`；失败记 warning，
  不改变量。
- **解析会跳过包含 fenced HTML 卡的消息体**，避免把卡里的 `_.set(...)` 当命令。
- 编辑消息的 P1 限制：只重算该楼，不级联后续楼层。

---

## 6. 前端面板运行时

### 6.1 面板

- 位置：`HomePage._buildChatInputBar` 返回的 `Column`，输入框上方。
- 一个会话一个常驻 WebView；切换会话时重建。
- 高度默认 240，clamp 120–480；`bottomContentPadding` 加了 `reservedHeight`。
- 头部：刷新、变量、全屏、设置、收起/展开；多卡时标题可下拉选择。
- 无卡自动隐藏；总开关关闭时聊天完全恢复旧版行为。
- 平台：`TavernPanelController.supported => PlatformUtils.isMobile`；桌面开关禁用并提示。

### 6.2 HTML 拼装顺序

`TavernHtmlBuilder.build` 在 `<head>` 后插入：

1. `<meta charset>` / viewport / host CSS。
2. `window.__TH_STATE__` 状态快照。
3. 内置库（jQuery → Lodash → Zod → Vue → Showdown → Toastr → js-yaml → SortableJS）。
4. `shim.js`。
5. 卡片原本的 `<head>` 内容与脚本。

安全：状态 JSON 把 `<` 转成 `\u003c`，并转义 U+2028/U+2029，消息内容里的 `</script>`
不能提前闭合注入脚本。

### 6.3 shim 暴露的表面

- 同步读：`getVariables`、`getChatMessages`、`getLastMessageId`、`getCurrentMessageId`、
  `getCurrentCharacterName/Id`、`getCharacterNames`、`substitudeMacros`、
  `Mvu.getMvuData`。
- 异步写：变量替换、`setChatMessages`、`Mvu.replaceMvuData/parseMessage`。
- 事件：`eventOn/Once/Emit/RemoveListener`。
- `initializeGlobal`、`waitGlobalInitialized`、`errorCatched`、`getScriptId`。
- `SillyTavern.getContext()`：`name1/name2/chat/chatId/characters/chatMetadata/...`。
- 新增：隐藏 `send_textarea` / `send_but`、`context.generate()`、`extensionSettings`
  （localStorage 持久化）。
- 内置库版本：jQuery 3.7.1、Lodash 4.17.21、Zod 3.23.8、Vue 3.5.13、Showdown 2.1.0、
  Toastr 2.1.4、js-yaml 4.1.0、SortableJS 1.15.2。清单在 `assets/tavern/LICENSES.md`。

### 6.4 Bridge 方法

| 方法 | 作用 |
| --- | --- |
| `variables.replace` | 写五作用域变量 |
| `chat.setMessages` | 文本/swipe/hidden 更新 |
| `chat.createMessages` / `chat.deleteMessages` | P1 打日志，不真正执行 |
| `slash.trigger` | 仅 `/hide`、`/unhide` |
| `composer.send` | **新增**：把卡片选项作为用户消息发送 |
| `prompts.inject/uninject` | 存到 conversation.extras，尚未拼进生成 |
| `mvu.replace` / `mvu.parse` | MVU 数据替换/解析 |

协议：JS → `{id, method, args}`；Dart → `window.__thResolve(id, result, error)`；
Dart → JS `__thEmit` / `__thUpdateState`。所有走 `runJavaScript` 的 JSON 都转义 U+2028/U+2029。

### 6.5 预设正则接入（2026-10-26）

**问题**：用户导入的预设用正则把 `<SUOT>...</SUOT>` 换成带 `<body>` 的 HTML fence。
Kelivo 之前只映射角色卡正则，预设 `extensions.regex_scripts` 被忽略，面板抽不到卡。

**实现**：

- `mapSillyTavernRegexScripts` 统一映射角色卡与预设正则。
- `mapPresetRegexScripts(preset)` 读 `preset.raw['extensions']['regex_scripts']`。
- `AssistantRegex` 新增 `minDepth` / `maxDepth`；`applyRegexRules` 新增 `depth` 参数。
- 规则模式映射：
  - `promptOnly: true` → 仅发送（send）。
  - `markdownOnly: true` 且非 promptOnly → 仅显示（visual）。
  - 两者都 false → 持久化（persist）。
- 面板抽卡前对每条消息计算 `depth = selected.length - 1 - index`，套用
  assistant + preset 的 visual 规则；`minDepth/maxDepth` 只影响声明了它的规则。
- 用户这份「夏瑾 天琴座」预设的真实规则：
  - `行动选项2`：`promptOnly` + `minDepth: 1` → 只影响发送给模型的旧楼，不影响显示。
  - `行动选项1`：`markdownOnly`、无深度限制 → **每一楼**的 `<SUOT>` 都会变成卡。
  - 因此面板会为所有含 `<SUOT>` 的楼层各生成一张卡，默认选最新一张，标题下拉可切旧卡。
- 裸 fence（``` 没有语言）只要内容含 `<body>` / `</body>` 就当作 HTML 卡，这是预设替换
  的常见形态。
- `$1` 捕获组展开支持替换串里的 `${...}` 模板字面量（只匹配 `$` + 1–2 位数字）。

### 6.6 面板预设解析与诊断（2026-10-26 晚）

**背景**：真机反馈“还是没有前端”。用真实预设跑 Dart 脚本验证：11 条正则、1 条视觉规则、
转换后能抽出 1 张卡，说明抽卡核心没问题；问题在运行时链路或装错包。

**修复**：

- 面板现在先 `await presets.loaded` 再扫描。`PresetProvider` 是懒加载的，首帧刷新可能
  早于预设加载完成，之前会永久错过，直到下一条消息。
- 监听 `PresetProvider` / `AssistantProvider`，绑定或导入变化后自动重扫。
- 新增 `PresetBinding.resolveEffectivePresetId`：与生成管线一致，对话绑定的预设 id
  失效时回退到助手预设、再回退到全局预设；空字符串覆盖仍然表示“明确禁用”。
  生成管线也改用这个函数，避免两边判断分叉。
- `TavernPanelController` 每次扫描后记录一行：
  `[refresh] messages=… preset=… rules=总/视觉 cards=… suot=… html=…`；
  若最新回复含 `<SUOT>` 但没有预设/没有规则/没抽到卡，会追加一条原因日志。
- 「设置 → 酒馆前端」新增诊断区：面板开关、当前对话、生效预设、预设正则（启用/视觉）、
  已识别卡片数、最新回复是否含 `<SUOT>`/HTML 卡、上次扫描时间、最近错误，以及
  “重新扫描”按钮。面板无卡时会整块隐藏，诊断区是唯一能直接看出断在哪一步的地方。

**卡内交互**：

- shim 在 `DOMContentLoaded` 时注入隐藏的 `send_textarea` 和 `send_but`。
- `SillyTavern.getContext().generate()` 读取 textarea 的值，调用 bridge `composer.send`。
- HomePage 把 `onSendText` 传到 `TavernPanel` → `TavernWebView` → bridge；
  实际调用 `HomePageController.sendMessage(ChatInputData(text: text))`。
- 卡片里的“直接发送 / 仅填入”开关用 `localStorage['__th_extension_settings']` 记住。

---

## 7. UI / 设置 / 本地化

### 7.1 设置入口

- 设置 → **酒馆前端**（面板隐藏时也能进）。
- 首次启用弹安全警告：任意 JS、可读当前对话、可访问网络。
- 设置项：总开关、MVU 开关、面板高度、**诊断区**、变量查看、清空当前聊天变量、
  运行日志、缓存提示。
- 非移动平台：开关禁用，显示“目前只在 Android 和 iOS 上可用”。

### 7.2 面板/查看器

- `TavernPanel`：标题、切换卡、刷新、变量、全屏、设置、收起。
- `TavernVariableViewer`：message / chat / character / preset / global 五栏只读查看。
- `TavernCardFullscreenPage`：复用同一 controller；退出时 `reloadWebView()` 重新挂 bridge。

### 7.3 l10n

- `app_en/zh/zh_Hans/zh_Hant.arb` 已加 tavern 键并跑 `flutter gen-l10n`。
- 品牌更名时只替换“指代本应用”的文案；上游 QQ 群名、爱发电链接、内部 provider 名保留。

---

## 8. 品牌更名（2026-10-25）

### 8.1 改了什么

- Android：`android:label="@string/app_name"`，新增
  `values/strings.xml`（Hearth）、`values-zh*`（炉边/爐邊）。
- iOS：`CFBundleDisplayName` / `CFBundleName`、usage descriptions、ShareExtension 显示名。
- macOS：`PRODUCT_NAME = Hearth`、bundle id、用途文案。
- Windows/Linux：窗口标题；Linux `APPLICATION_ID`。
- `applicationId` / iOS bundle ids：`io.github.opws24.hearth`。
- Dart 内所有面向用户的 Kelivo 字样：Hearth / 炉边 / 爐邊。
- `aboutPageAppName`、`settingsShare`、备份/迁移/重启提示、通知标题等。
- User-Agent / MCP OAuth client name / OpenRouter app title 也改为 Hearth。

### 8.2 有意没动

- Dart 包名 `Kelivo`（全项目 import 不动）。
- Kotlin/Java 包名与 Android `namespace`（避免搬源码）。
- `KelivoIN` provider、`.kelivo-version` 文件标记、`KelivoFileUri` 等内部标识。
- `psyche.kelivo://` OAuth scheme、iOS App Group `group.psyche.kelivo`
  （动了会破坏授权/签名链）。
- 上游 QQ 群名、爱发电链接。

### 8.3 影响

- 新包名在 Android 上等于新应用：**不会覆盖旧 Kelivo**，旧数据要先导出，再在新版导入。
- 签名未变；同包名的后续版本可正常升级。
- 应用图标、启动图仍是上游素材，没有重做。

---

## 9. M0 清理 / 瘦身

### 9.1 删除的死文件（17 个，约 1,660 行）

`more_page.dart`、`mcp_conversation_sheet.dart`、`selection_toolbar.dart`、
`message_edit_page.dart`、`kelivo_fetch_inmemory.dart`、`mirror_catalog.dart`、
`macos_window_position.dart`、4 个 desktop memory/profile pane、4 个 responsive helper、
`chat_gradient_background_preview.dart`、`theme_provider.dart`。

注意：`lib/shared/pages/webview_page.dart` **没有删**，仍被 `message_more_sheet.dart` 使用。

### 9.2 移除本地语音

- 删 `sherpa_asr_service.dart`、`sherpa_model_manager.dart` 及相关测试。
- 去掉 `AsrServiceKind.sherpaOnnx`、`SherpaOnnxAsrOptions`、provider 字段、模型下载 UI。
- 保留 system / cloud ASR。
- APK 省约 7MB。

### 9.3 结果

- arm64 APK：35.9MB → **28.7MB**。
- 产物仍保留 universal APK 备用。

---

## 10. 验证记录

### 10.1 测试

| 命令 | 结果 |
| --- | --- |
| `flutter test test/core/tavern` | 31 passed |
| `flutter test test/core/services/sillytavern test/features/home/widgets/message_list_view_card_visibility_test.dart` | 59 passed |
| `flutter test test/core/services/sillytavern/preset_regex_mapping_test.dart` | 4 passed |
| 宏/世界书专项 | 35 passed |
| sherpa 移除后的 ASR/备份专项 | 41 passed |

新增测试：

- `test/core/tavern/`：变量路径、快照、卡提取、楼层映射、MVU parser/service、HTML builder。
- `test/core/services/sillytavern/st_macro_renderer_variable_test.dart`。
- `test/features/home/services/message_builder_worldbook_macro_test.dart`。
- `test/core/services/sillytavern/preset_regex_mapping_test.dart`。

### 10.2 全量测试的注意事项

全量 `flutter test` 约 4,988 passed / 63 failed。已修掉 2 个与 `tavern_var` 新 entity
相关的真实失败；其余集中在 Windows 本机环境：

- 临时目录文件锁 `PathAccessException`。
- `/` 与 `\` 路径分隔符断言。
- backup isolate/lease 计时。

不要把这些当成逻辑回归。

### 10.3 Analyze

- 本次改动文件 `dart analyze --fatal-infos`：**No issues found**。
- 全量 `dart analyze lib test` 仍有既有问题（`mcp_provider` 2 个 warning、
  `chat_api_helpers`/`openai_images` warning、`app_database.g.dart` deprecated info），
  与酒馆改动无关。

### 10.4 APK 校验

- 包名 `io.github.opws24.hearth`，label Hearth / 炉边 / 爐邊。
- 16KB zipalign 通过（`zipalign -c -P 16 4`）。
- `assets/flutter_assets/assets/tavern/` 11 个文件齐全。
- cargokit 关键 `.so` 存在：`libsuper_native_extensions.so`、
  `libirondash_engine_context_native.so`。
- 已确认 APK 内 shim 包含 `composer.send`、`send_textarea`、`generate`。
- 已确认 AOT 含 `mapPresetRegexScripts`、`resolveEffectivePresetId`、`TavernDiagnostics`。
- 已用真实预设文件跑脚本验证：11 条正则 → 1 条视觉规则 → 抽出「夏瑾 · 回应选项」卡。
- 没有 Android 设备连接（`adb devices` 为空），**没有做真机 E2E**。

---

## 11. 构建环境与命令

### 11.1 路径

- Flutter：`C:\Users\jwz\flutter\flutter\bin\flutter.bat`
- Dart：`C:\Users\jwz\flutter\flutter\bin\dart.bat`
- JDK：`C:\Users\jwz\tools\jdk\jdk-17.0.20.1+1`
- Android SDK：`C:\Users\jwz\android-sdk`
- Python3 垫片：`C:\Users\jwz\kelivo-pybin`
- 项目：`C:\Users\jwz\dev\kelivo`

### 11.2 构建前导出

```bash
export JAVA_HOME='C:\Users\jwz\tools\jdk\jdk-17.0.20.1+1'
export ANDROID_HOME='C:\Users\jwz\android-sdk'
export ANDROID_SDK_ROOT='C:\Users\jwz\android-sdk'
export PATH="/c/Users/jwz/kelivo-pybin:$PATH"
```

### 11.3 常用

```bash
cd /c/Users/jwz/dev/kelivo
flutter pub get
flutter gen-l10n
dart format lib test
dart analyze --fatal-infos lib test
flutter test test/core/tavern
flutter build apk --release --split-per-abi
```

### 11.4 产物检查

```bash
APK=build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
AAPT=/c/Users/jwz/android-sdk/build-tools/36.0.0/aapt2.exe
ZA=$(ls -d /c/Users/jwz/android-sdk/build-tools/*/zipalign.exe | tail -1)

"$AAPT" dump badging "$APK" | grep -E "^package|application-label"
"$ZA" -c -P 16 4 "$APK"
unzip -l "$APK" | grep -E "libsuper_native_extensions|assets/tavern"
sha256sum "$APK"
```

---

## 12. 当前 APK

| 项 | 值 |
| --- | --- |
| 路径 | `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` |
| 方便路径 | `C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-tavern-fix-2026-10-26-arm64.apk` |
| 大小 | 28.7MB（30,137,549 bytes） |
| sha256 | `b64d6a24fcb18f5b5b17f05dca9b746ca80d44e49e02a9231b31e9178b2005f5` |
| 包名 | `io.github.opws24.hearth` |
| 版本 | 1.2.6（arm64 versionCode 2073） |
| 其他 ABI | `app-armeabi-v7a-release.apk` 28.9MB、`app-x86_64-release.apk` 29.4MB |

---

## 13. 已知限制 / 坑

### 13.1 功能限制

1. **真机 E2E 未做**：没有设备；面板渲染、变量持久化、MVU 数字变化只经过单元测试和构建验证。
2. **依赖 CDN 的卡**：部分卡 `import` `testingcf.jsdelivr.net` 的 Pinia/async-wait-until；
   本机 curl 访问该域名失败，手机网络未验证。P1 不拦截 CDN。
3. **`injectPrompts` 只存不拼**：存在 `conversation.extras['tavern.injections']`，生成时没有
   拼进请求。
4. **编辑消息不级联**：只重算该楼 MVU，不改后续楼层。
5. **聊天正文仍显示原始 `<SUOT>`**：面板显示卡，但正文没有隐藏卡片源；同一个选项卡会出现
   两份（一份原文、一份面板）。
6. **“仅填入”模式未回填**：卡片写进隐藏 textarea，不会填到可见输入框；默认“直接发送”
   已可用。
7. **桌面端不支持面板**：Windows/Linux 的 WebView 栈不同，开关禁用。
8. **不保证所有 JSR 卡**：P1 不执行任意用户脚本；依赖完整 TavernHelper 表面的卡可能报错。

### 13.2 构建 / 环境坑

1. **不要装错包**：`com.psyche.kelivo` / 标签 `Kelivo` 的旧包没有面板；Hearth 是独立
   applicationId，不会覆盖旧 Kelivo。装完桌面应出现「炉边 / Hearth」。
2. **面板无卡会整块隐藏**：测试卡是否生效时，先看「设置 → 酒馆前端 → 诊断」：
   面板开关、生效预设、正则条数、卡片数、最新回复是否含 `<SUOT>` 一目了然。
3. `sqlite3` 必须保持 `3.5.2`。
4. 每次构建确认 `android/app/src/main/jniLibs/<abi>/` 有
   `libsuper_native_extensions.so` 和 `libirondash_engine_context_native.so`；否则可能黑屏。
5. `android/gradle.properties`、`linux/macos/windows` generated plugin 文件有本地改动，
   不要盲目 checkout。
6. `analysis_options.yaml` 有本地改动（排除 platform 目录），未提交。
7. 卡检测要求 fenced `html/htm/rawhtml/raw_html` 且含 `<body>` / `</body>`；裸 fence
   只要含 `<body>` 也接受；未闭合 fence 不渲染（流式安全）。
8. 一个 `WebViewController` 只能挂一个 `WebViewWidget`；全屏页退出靠 `reloadWebView()`。
9. `TavernPanelController` 初次 refresh 用微任务延后，避免 build 期间 notify。
10. HomePage 读取 panel controller 包在 try/catch 中，测试环境没有 provider 时退化为隐藏。
11. 变量宏逐轮变化：放前缀会破坏缓存；设置页只提示，不做隐式改位置。

---

## 14. Git 状态

### 14.1 本分支关键提交

```
e49d551d fix(tavern): keep preset cards detectable
83f21967 fix(tavern): apply preset regexes before extracting cards
1cec49fe chore: rebrand the app as Hearth
26b188cf docs(tavern): sync the test count and settings list
0d97df16 docs(tavern): update the final APK hash
3051bc21 fix(tavern): prevent message content from closing injected scripts
25629b50 docs(tavern): record full-suite results and known Windows failures
698c6c9c docs(tavern): refresh the final APK hash
1866d3b2 docs(asr): drop the local recognizer from the provider comment
561d431c chore(tavern): skip panel refresh on unsupported desktop targets
5eb00ffc docs(tavern): update final APK hash
bf5ddef5 docs(tavern): note the panel height control
d1e98159 feat(tavern): add a panel height control
479b5bda docs(tavern): record final APK hash and mobile-only panel
37874271 fix(tavern): refresh the panel when messages or swipes load
915390f3 feat(tavern): limit the frontend panel to mobile
2216eea0 fix(tavern): mirror stat_data into display_data after MVU updates
4a44fb60 test: cover the tavern variable entity kind in backup fixtures
9cfd6608 docs(tavern): record M0 slimming and the 28.7MB arm64 APK
1a761989 chore: remove local sherpa/onnx speech recognition
4df63601 chore: remove unused pages and helpers
f08e585d docs(tavern): update P1 handoff after the panel implementation
66edae4e fix(tavern): avoid parsing card scripts as MVU commands
89830219 feat(tavern): add the long-lived frontend card panel
dabb988b feat(tavern): feed MVU state and chat events from the home pipeline
c3de7f5a feat(tavern): add variables, MVU core and prompt macros
```

### 14.2 未提交（有意保留）

```
analysis_options.yaml                         # 本地分析排除配置
android/gradle.properties                     # 离线 gradle 配置
linux/macos/windows generated plugin files    # 本机构建生成
tool/_dump_v4_ddl.dart                        # 调查脚本，去留待定
tool/create_v4_skeleton.dart                  # 调查脚本，去留待定
```

### 14.3 推送

**没有 push。** 按约定，push 前必须询问用户。

---

## 15. 接下来（按优先级）

### P1-F 真机验收

用新 APK：

1. 旧 Kelivo 先导出备份；新 Hearth 全新安装后导入（包名不同）。确认装的是
   `io.github.opws24.hearth` / 炉边，不是旧 `com.psyche.kelivo` / Kelivo。
2. 设置 → 酒馆前端 → 启用（过安全警告），并确认生效预设是「夏瑾 天琴座」。
3. 看设置页「诊断」：应显示面板已启用、生效预设、正则 10/1、卡片数 > 0、
   最新回复含 `<SUOT>`。若卡片数为 0，按提示处理：
   - 预设“未绑定” → 到提示词预设里启用/绑定；
   - 正则 0/0 → 预设没有带 `regex_scripts`，重新导入原始 JSON。
4. 打开带选项卡/状态栏的聊天：
   - 面板出现，默认选最新卡；这份预设的视觉规则不限深度，旧楼层也会各有一张，
     标题下拉可切换。`行动选项2` 是 prompt-only，只影响发给模型的旧楼。
   - 点选项 → 直接作为用户消息发送。
   - MVU 数字变化、重启/切会话后仍保留。
5. 100+ 楼滚动，确认只有一个 WebView、无 OOM/明显卡顿。
6. 看设置页运行日志，有报错就按卡实际缺的 API 补 shim。
7. 若仍然没有面板：把诊断区截图/数值和运行日志发回来，按 `[refresh]` 那一行定位。

### 后续 P1 打磨

- 隐藏聊天正文里的卡片源（视觉正则已算出 HTML，可在启用面板时把卡 fence 从正文隐藏）。
- “仅填入”回填可见输入框（bridge `composer.fill` + 输入控制器）。
- `injectPrompts` 拼到请求尾部（与预设 tail 一致，避免破坏前缀缓存）。
- 变量查看器支持编辑。
- CDN 依赖卡的处理（本地化 Pinia/async-wait-until 或资源拦截）。

### M6（单独 lean 分支）

- 删 workspace/终端/skills、MCP/工具调用、桌面端。
- 不要和 P1 混提交，上游合并会更疼。

---

## 16. 决策日志

| 决策 | 原因 |
| --- | --- |
| 一个会话一个面板 WebView | 每条消息一个 Chromium 实例会 30–50MB/个，100 楼直接 OOM；共享父页面才能支持 `initializeGlobal` |
| 自己写 shim，不搬 JSR | JSR 是前端运行时依赖 ST DOM/100+ API，且许可证不兼容 |
| MVU 用 Dart 原生核心 | 不执行上游 bundle；只实现卡实际需要的命令子集 |
| 变量用 extras + entity rows | 不新增 schema；备份/同步自动覆盖 |
| 变量宏不自动挪位置 | 前缀内容逐轮变化会破坏前缀缓存；取舍交给用户 |
| 预设正则只在抽卡前应用 visual | 保持消息原文不变；和酒馆 `markdownOnly` 语义一致 |
| 深度规则在面板里计算 | 酒馆的 `minDepth/maxDepth` 依赖“距离最新楼层”，不能用全局规则一把套 |
| `composer.send` 而不是完整 `generate` | 只是为了选项卡把选中文本发出去；不打开完整生成 API 的口子 |
| 保留 Dart 包名 / 换 applicationId | 包名改动会波及全项目 import；applicationId 决定安装身份和数据沙盒 |
| 保留 `psyche.kelivo` scheme / App Group | 与安装包名解耦，改了对用户没有收益，反而可能破坏 OAuth/签名 |

---

## 17. 上下文被压缩后，先读这里

- **先读 §0.1 最新一条迭代日志**，再看 §0 的一分钟接手。
- 当前状态：**P1 + M0 + 更名 + 预设正则 + 预设绑定/诊断已完成，APK 已出，未推送，
  等真机验收。**
- 当前要验证的场景：装对「炉边」包 → 启用面板并绑定预设 → 诊断区卡片数 > 0 →
  输入框上方出现选项卡 → 点击选项直接发送。
- 改代码前先看：`lib/core/tavern/providers/tavern_panel_controller.dart`、
  `lib/core/services/sillytavern/character_card_mapping.dart`、
  `assets/tavern/shim.js`、`lib/utils/assistant_regex.dart`。
- 出包前确认三件事：`sqlite3 3.5.2`、cargokit 两个 `.so`、`flutter gen-l10n` 已跑。
- **不要**在未询问用户时 push；**不要**盲目 revert 本机 gradle/generated 文件；
  **不要**复制 JS-Slash-Runner 源码。
- 更细的 P1 交接：`docs/tavern-p1-progress.md`。
