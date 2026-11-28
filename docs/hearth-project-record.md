# Hearth 工程记录书（Kelivo 分支）

更新：2026-11-26
分支：`feat/tavern-protection`（本地提交，未推送）
仓库：`C:\Users\jwz\dev\hearth\app`
主 APK：`C:\Users\jwz\dev\hearth\release\1.2.7\hearth-1.2.7-prompt-inspector-2026-11-25.apk`

> **2026-11-26 目录整理**：源码从 `C:\Users\jwz\dev\kelivo` 移到
> `C:\Users\jwz\dev\hearth\app`；APK、转换器、预设、调研仓库都收进
> `C:\Users\jwz\dev\hearth\`。接手先读
> `C:\Users\jwz\dev\hearth\docs\炉边交接文档.md`。下文历史条目里的旧路径按当时记录
> 保留，不再逐一回改。

> 这是本项目的**主记录**。更细的 P1 交接材料在
> [`docs/tavern-p1-progress.md`](tavern-p1-progress.md)，但日常恢复上下文先读本文。

---

## 0. 一分钟接手

- 这是 Kelivo 的个人分支，已改名 **Hearth / 炉边 / 爐邊**；Android 包名
  `io.github.opws24.hearth`，Dart 包名仍是 `Kelivo`。
- 已完成：酒馆前端卡 P1（变量/MVU/宏/shim）、**卡片内嵌到助手楼层**、M0 瘦身、品牌更名、
  预设正则与选项卡发送修复、预设绑定/冷启动刷新修复、前端诊断。
- 已出包：arm64 28.7MB，sha256
  `ae760c03a3cfaa6eb46c23d340375d847254bf8b847605842b451670a9804ffd`。
- **装包提醒**：旧包 `com.psyche.kelivo` / 标签 `Kelivo`（桌面 `工具\apk` 里 10 月 24 日
  的 94MB 包）**根本没有前端卡代码**。必须安装 `io.github.opws24.hearth` / `炉边`。
- 尚未做：真机 E2E（滚动手感、卡片高度、长聊天内存）；真机确认后再决定是否需要活跃卡上限。
- 规矩：**push 前必须问用户**；缓存位置取舍归用户；不复制 JS-Slash-Runner 代码。

### 0.1 迭代日志（每完成一版追加一条）

> **约定**：每次完成一版可交付的迭代（功能或修复已出包），在本节**最上面**追加一条，
> 写清目标、改动、验证、产物、提交；未出包的中间过程不单独记。更早的历史见 §2。

#### 2026-11-28 · TavernBridge v2 + 声明式扩展包（dev 共存测试版）

**目标**：在不复制 `JS-Slash-Runner` 代码的前提下补齐前端卡高频 Bridge API，落地零代码执行的声明式扩展包系统，并提供不覆盖手机正式版的独立测试 APK。

**改动**（分支 `feat/tavern-bridge-v2`，提交 `5856ada6` ~ `27cd0512`）：

- **Phase 1 Bridge API 补齐**：
  - 新增 `TavernWorldbookMapper` 与世界书 CRUD/绑定接口（`getWorldbookNames`/`getWorldbook`/`replaceWorldbook`/`createWorldbookEntries`/`deleteWorldbookEntries`/`getCharWorldbookNames`/`rebindCharWorldbooks`）；
  - 接入 `createChatMessages` / `deleteChatMessages`；
  - 新增后台静默生成 `generateRaw`（通过 `resolveChatModel` 解析对话/助手/全局模型，调用 `ChatApiService.generateMessage(..., stream: false)`）；
  - `_triggerSlash` 扩展 `/send`、`/echo`、`/getvar`、`/setvar`。
- **Phase 2 声明式扩展包**：
  - 新增 `TavernExtensionPack`、`TavernExtensionStore`、`TavernExtensionInjector` 与管理页 `TavernExtensionsPage`（设置 → 酒馆前端 → 声明式扩展包）；
  - 支持导入 `hearth_extension_v1` 与 SillyTavern 正则脚本 JSON，覆盖提示词注入（`system_head`/`system_tail`/`chat_depth`）、发送/显示正则及全局变量默认值。
- **Android 共存配置**：新增 `prod` / `dev` flavor，测试版包名 `io.github.opws24.hearth.dev`（桌面名「炉边测试版」）。
- **测试辅助与调研**：拉取 `LittleWhiteBox` 与 `JS-Slash-Runner` 至 `research/`；新增 `presets/test-bridge-v2-card.json`。

**验证**：新增 `tavern_bridge_v2_test.dart`（3 项）与 `tavern_extension_pack_test.dart`（3 项）；预设 + 酒馆 + 续写共 **106 项全绿**；改动范围 `dart analyze --fatal-infos` 零问题；`verify_apk.sh` 校验通过。

**产物**：`release/1.2.7-dev/hearth-1.2.7-dev-74-2026-11-28-27cd0512.apk`
（36,043,197 bytes，sha256 `7d1b50176fe0dfb8d6fd784d1c62a344696bbf17aec86b06ba6bac3edb33d529`）。

#### 2026-11-25 · 本轮提示词查看器

**目标**：让用户直接看到「模型到底读到了什么」，而不是猜或翻日志。

**改动**：

- 新增 `TavernPromptCapture`：在所有 pass（预设渲染、世界书、发送层正则、守护层）之后
  捕获最终 `apiMessages`、模型、渠道、max_tokens、本轮注入层；内存保留最近 5 次。
- 新增「本轮提示词」页（设置 → 酒馆前端）：元信息、注入层、角色筛选、逐条展开/复制、
  一键复制全部、清空；多模态内容压成 `[图片]` / `[文件]`。
- 新增 17 个 ARB 键 × 4 语言。

**验证**：`textOf` 多模态压平、环形缓冲上限、导出格式共 3 个测试；预设 + 酒馆 + 续写
共 102 项全绿；定向 analyze 无问题。

**产物**：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.7-prompt-inspector-2026-11-25.apk`
（36,021,085 bytes，versionName 1.2.7 / versionCode 74，
sha256 `c0b0348bc5a47065f83179eb7d54f9a34b2a26503983179eb65e12df8753bfc4`，
6 个 cargokit .so 已确认）。此前同名功能的 1.2.6+73 包已被这一版取代。

#### 2026-11-25 · 路由报告（把日志里的结论拿出来）

**目标**：防路由的结论原来只打在调试日志里，用户既看不懂也不方便翻；把它变成界面上
可读的记录。

**改动**：

- 新增 `TavernRouteCheck`（时间、对话、请求模型、返回模型、判定、原因、本轮注入层），
  存在 `tavern.route.checks`，最多 20 条。
- `TavernRequestPlan` 增加 `routeNote`（`verify_off` / `scope_out`）；生成结束时无论
  一致、被换还是未校验都会写一条记录。
- 新增「路由报告」页（设置 → 酒馆前端 → 路由报告）：一致/被换/未校验 + 请求与返回模型
  + 未校验原因 + 本轮注入层；可清空。
- 守护层面板里直接显示「上一轮：一致 / 被换 / 未校验 · 模型」，不用进报告页。
- 新增 15 个 ARB 键 × 4 语言。

**验证**：新增 `TavernRouteCheck` 往返测试和 `routeNote` 断言；预设 + 酒馆 + 续写
共 99 项全绿；定向 analyze 无问题。

**产物**：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-route-report-2026-11-25.apk`
（36,006,525 bytes，sha256 `58450d8b7ff5af04ee0af077973e2d3a5469f21dc31307d23285ac29b96f1c0d`，
6 个 cargokit .so 已确认）。

#### 2026-11-24 · 守护层控制面板（AR6 四卡 + 范围）

**目标**：给守护层一个可见的控制面，不再只能改预设 JSON；把 AR6 的「范围」按原意补上。

**改动**：

- `TavernProtectionConfig` 增加 `scope` / `scopeList`，`scopeAllows()` 复刻 AR6 的
  `scopeMatch`（大小写无关子串、空列表=全部、空模型名=在范围内）。
- 按 AR6 原意，范围只控制**路由校验**（`_expectedModel` 返回 null），破甲/抗截断/钉路由
  仍对所有模型生效。
- `TavernSettings.protectionDefault`：新增用户级默认（`tavern.protection.default`），
  优先级 对话覆盖 > 用户默认 > 预设块。
- 新增 `showTavernProtectionSheet`（`lib/features/tavern/widgets/`）：总开关、防路由
  （钉参数/校验/别名/范围）、破甲档位、抗截断（开关/长度锚/续写轮数）、叙述层（防媚/防全知）。
  对话入口写在「上下文管理」面板，全局入口写在「设置 → 酒馆前端」。
- PVP 不重复实现：面板直接显示「自动重试」的开关状态，重发仍由 设置 → 显示 → 自动重试
  负责（已覆盖 429/503/超时/断网），避免双重退避。
- 新增 6 个 ARB 键 × 4 语言并重新生成 l10n。

**验证**：新增范围与优先级测试；预设 + 卡片 + 续写共 67 项全绿；定向
`dart analyze --fatal-infos` 无问题（全库仍有 11 条既有 lint，均在未改动的文件中）。
全量 `flutter test` 在本机受 `build/native_assets/windows/sqlite3.dll` 占用影响无法跑完，
属既存环境问题。

**产物**：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-protection-panel-2026-11-24.apk`
（36,001,493 bytes，sha256 `7f2544e5d3156b951e8e737c3d5e6266242ca937739a1494f2ecde94433366ae`，
6 个 cargokit .so 已确认）。

#### 2026-11-23 · 守护层格式冲突修复（思考 / 前端同时消失）

**现象**：装新包 + 导入清壳预设后，`<game>` 消失，但模型的 `<think_nya>` 伪思考卡和
`<summary>`/`<options>` 前端面板一起不出现，正文只剩纯叙述。

**根因（代码确认）**：守护层 `TAVERN_JAIL_POLICY` 的 `<format>只交正文：不写说明、不写摘要`
被追加在 system prompt 最末尾（预设格式规则之后）。清壳预设之前没有
`extensions.kelivo.protection`，守护层不生效；导入清壳版后才注入，模型按最后一条指令
丢掉所有结构标签。`truncationTail` 的「不做归纳」也会压制场记卡。

**改动**：`tavern_protection_profile.dart` 的 `<format>` 改为「预设规定的结构标签属于格式，
照常完整输出」；`truncationTail` 的「不做归纳」限定到正文收尾，并显式放行场记/小结/选项块。
预设 JSON 不需要重新生成（文本在 App 里，不在预设里）。

**验证**：新增 `protection text exempts the preset structural blocks` 回归测试；预设 +
卡片抽取 + 续写共 64 项测试全绿。

**产物**：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-format-fix-2026-11-23.apk`
（35,981,777 bytes，sha256 `09205f128dad420f8468a4470858728b0e66a75dfc4fa947938e2e760d7e4ee9`，
3 ABI 的 `libsuper_native_extensions.so` / `libirondash_engine_context_native.so` 已确认）。

#### 2026-11-23 · 预设清壳 / 发送层正则 / 关原生思考 / 前端卡默认开启

**目标**：把 Meowssiah 这类 SPreset 预设真正清洗成 Hearth 能直接跑的样子：不再外露
`<game>`、不再发送 `<<<|catgodml|...>>>` 死标记、不再「原生思考 + `<think_nya>` 伪思考」
跑两遍；并让预设自带的 `promptOnly` 正则真正作用于发给模型的历史，控制上下文膨胀。

**改动**（`feat/tavern-protection`，提交 `f77eec67`）：

- 新增 `TavernPromptSanitizer`：渲染预设时删除 `<<<|catgodml|...>>>`、`<|sep|>`、
  `<|merge|>`、`<run_tool_replacement>`；只由标记组成的条目变空后被跳过。
- 新增 `PresetSendRegex`：`extensions.regex_scripts` 里的 `promptOnly` 规则现在同时作用于
  发送历史，按 SillyTavern `minDepth` 计算距最新消息的深度；助手自己的规则保持原行为。
  这修复了「思维链对 AI 隐藏」「旧楼层只留 summary」此前只改界面、不改请求的问题。
- `PresetGenerationResolver.thinkingBudgetOverride`：预设 `show_thoughts: false` 或
  `reasoning_effort: "off"/"none"` → 原生思考预算 0；对话 `generation.thinkingBudget`
  可覆盖；助手显式设置优先。`PreparedGeneration` / `GenerationContext` 透传，
  推理状态改为在请求准备之后初始化。
- 酒馆面板 `tavern.panel.enabled` 默认改为开启：否则预设的 HTML/`<think_nya>` 视觉规则
  不运行，气泡里只剩 `HTML >` 折叠代码块。
- `tool/apply_tavern_protection.dart` 默认清壳：关闭 `<game>` 包裹条目、删除 170 KB
  `SPresetSettings` 条目与 `extensions.SPreset` / `tavern_helper`，并追加显示层 + 发送层
  的 `<game>` 清理正则；新增 `--no-clean-shell` 与 `--materialize`
  （把 charm/know 文案写成真实 prompt 条目，同时关闭对应档位避免重复注入）。
  输出预设的 `name` 改为文件名，避免和原版同名无法区分。
- `TavernCardExtractor` 围栏归一化：正则替换把 ``` 粘在正文后面（`正文。``` `），
  或结束围栏后紧跟中文时，先把围栏挪到独立行再抽取。否则整段 HTML 只能以
  `代码 >` / `html >` 折叠块外露，而不是内嵌卡片。

**验证**：

- 新增 12 个单测（sanitizer 3、发送层正则 4、思考开关 5）；`test/core/services/preset`
  共 52 项全绿；续写回环测试 2 项全绿。
- `dart analyze --fatal-infos lib test`：新增代码零问题；剩余 11 条为分支既有
  （mcp_provider、openai_images、生成的 app_database.g.dart）。
- 用真实 Meowssiah 跑 CLI：673 KB → 98/100 KB，`show_thoughts=false`，38 个
  catgodml 条目清零，`<game>` 条目在 prompts 与 `prompt_order` 两侧同时禁用，
  `SPresetSettings` 与脚本死数据已移除，两条 `<game>` 清理正则已写入；
  加强版多出一条 `🛡️守护层·叙述` prompt。
- 端到端渲染验证：37/38 个启用条目，渲染结果中 `catgodml` 与 `<game>` 均为 0，
  材料化叙述层出现在尾部 system 消息。
- 卡片抽取新增 2 个「围栏粘连」用例，`tavern_card_extractor_test.dart` 9 项全绿。

**产物**：

- 预设：`C:\Users\jwz\Desktop\新建文件夹\Meowssiah-2.1.7-守护版.json`（清壳 + strong +
  1800 字锚，charm/know=off）、`Meowssiah-2.1.7-守护加强版.json`
  （charm/know=mid，叙述层写进 prompts）。
- APK：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-preset-clean-2026-11-23.apk`
  （35,981,281 bytes，sha256
  `4e6b0e57ed8bf346109893f8edd98bab6d9ccd28d7262f2868962dcd994ca962`；
  universal，arm64/armeabi-v7a/x86_64 三套 cargokit `.so` 均已确认）。
- **未做**：前端预设条目开关面板；`desens` 脱敏；幽灵名探针；工具破甲；
  对 `<user>` 占位符做宏替换。

#### 2026-11-22 · 预设守护层：防截断 / 破甲 / 防路由 / 叙述层

**目标**：导入的 SillyTavern 预设（Meowssiah 一类）和酒馆插件（卢克之光 Anti-Route 4.6.7）
在 Hearth 里也能得到防截断、破甲破限、文风/防全知和防路由效果。插件是 JS，Hearth 不跑
TavernHelper，因此把请求侧算法移植成 Dart，不依赖前端。

**改动**（`feat/tavern-protection`，提交 `408c39d4`、`60f097ee`）：

- 新增 `TavernProtectionConfig`（模型）与 `luke467` 内置档案；配置写在预设自身 JSON 的
  `extensions.kelivo.protection`，也接受对话 `extras['tavern.protection']` 覆盖。
- 新增 `TavernRequestEnricher`，在生成前最后一步只改请求副本：
  - 话术中和（仅 system 段；标签/代码/宏/链接整段放过）；
  - 叙述层（charm/know：off/lite/mid/full，贴末条 user）；
  - 抗截断（字数锚 1800、收尾契约、不要收尾语；预设自带同类规则时自动让位）；
  - 破甲档（off/safe/strong/supreme/only）：授权头、稀释垫片、创作政策、底部接管、
    至尊声明；全部带 marker 幂等；
  - 路由钉死：OpenAI 兼容渠道 `allow_fallbacks=false`；Gemini `safetySettings=BLOCK_NONE`；
  - `max_tokens` 只抬不降：1800 字锚 → 3496，上限 8192。
- 运行时防截断：`sendMessageStream` 在 `length`/`max_tokens` 时自动续写（默认最多 2 轮），
  吞掉中间 `Finish`，第二轮的文本按同一 id 并入同一条消息；`stop`/工具轮不触发。
- 防路由观测：`Finish` 新增返回模型名（OpenAI chat/Responses、Gemini、Claude 均已接入），
  与请求模型归一化比较，不一致时 `debugPrint` 记录，不改消息。
- `tool/apply_tavern_protection.dart`：把档案写进预设 JSON，重新导入 Hearth 即生效。

**验证**：

- 新增 18 个单测：配置解析/覆盖、话术中和、叙述层、抗截断让位、token 保底、路由字段、
  safe/only 档、Claude/Gemini 单 user 轮次、模型名归一化、两轮续写合并（loopback SSE）。
- `test/core/services/preset` 全绿（41 项，含旧预设解析/渲染/采样用例）。
- `dart analyze --fatal-infos lib`：新增代码零问题；剩余告警均为分支既有
  （mcp_provider、openai_images、生成的 app_database.g.dart）。
- `claude_files_test.dart` 2 项失败为 Windows 路径分隔符（`upload\chart.png`）既有问题，
  与本次改动无关。
- 已生成 `Meowssiah-2.1.7-守护版.json` 与 `-守护加强版.json`（charm/know=mid），原文件未动。

**产物**：

- 代码：`lib/core/models/preset/tavern_protection.dart`、
  `lib/core/services/preset/tavern_{protection_profile,protection_resolver,request_enricher}.dart`。
- 预设：`C:\Users\jwz\Desktop\新建文件夹\Meowssiah-2.1.7-守护版.json`（strong+抗截断）、
  `Meowssiah-2.1.7-守护加强版.json`（再开 charm/know=mid）。
- APK：`C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-tavern-protection-2026-11-22-arm64.apk`
  （35,982,925 bytes，sha256
  `4b51926600589ee01e6bac30e5e7a26cd628cd992149272fca823e4aab14214e`）。
  构建命令：`JAVA_HOME=D:/360Downloads/Java_JDK21`
  `ANDROID_HOME=C:/Users/jwz/android-sdk flutter build apk --release --target-platform android-arm64`。
- **未做**：前端开关面板；`desens` 设定段脱敏；幽灵名探针/双通道指纹；工具破甲；
  直接导入 TavernHelper `.json` 脚本。

#### 2026-11-04 · 备份转换器 v1.1：按角色拆分导入包

**目标**：用户想按助手/角色分批导入 TauriTavern，而不是每次搬全部数据；顺带评估手机端。

**改动**：

- `kelivo_to_st.py` 新增 `--split-characters` / `split_by_character`：先正常转换，再拆成
  `<输出名>-分角色/` 文件夹：
  - `00-共享资源.zip`：所有世界书 + 预设，导入一次；
  - `<角色名>.zip`：只含该角色 PNG 卡和 `chats/<角色>/` 下的 JSONL。
  - `ConversionResult.packages` 记录每个包的角色/对话/消息数；进度增加 `split` 阶段。
- GUI 增加“按角色拆分：每个角色一个导入包（推荐分批导入）”复选框；拆分完成会显示
  包数量和文件夹，`打开输出目录` 直接打开拆分目录。
- 版本升到 1.1；输出窗口增高，避免新增选项把日志区挤没。
- 文档/使用说明补充分角色导入顺序：先 `00-共享资源.zip`，再按需导角色包。
- **手机端**：没有做 Android 单机转换 App。转换依赖 Python + SQLite 全量读写，做手机端
  需要另起 Chaquopy/Kivy 工程；当前“电脑转换 + 只把需要的角色包传手机”已能满足分批导入，
  手机端仍只负责 TauriTavern 导入。用户表示不能就算了。

**验证**：

- 3 个单元测试通过（原端到端、`run_conversion` API、`split_by_character`）。
- 小备份 GUI 冒烟：拆分后生成 `00-共享资源.zip` + `Test Char.zip`；共享包含世界书/预设，
  角色包只含卡和聊天，包内为 1 对话 / 3 消息。
- CLI `--split-characters` 实跑同样通过。
- 打包后 1.1 exe 启动、界面截图检查；新增选项显示正常，日志区高度恢复。

**产物**：

- `C:\Users\jwz\Desktop\工具\炉边备份转换器\`
  - `HearthBackupConverter.exe`，13,351,889 bytes，sha256
    `e7d8b9b616bf38d1ba51016e47d1201fc944219e9b9861fac33c1464255ae322`
  - `使用说明.txt`（1.1，含分角色导入和手机端说明）
- 源码：`C:\Users\jwz\dev\kelivo-st-migrator`，本地提交 `3b4bd3c`（未 push）
- 界面截图：`kelivo-st-migrator/docs/hearth-backup-converter.png`

#### 2026-11-03 · 炉边备份转换器 GUI（Windows 单文件 exe）

**目标**：用户不想敲命令行，要一个能直接双击的备份转换软件：选炉边备份 → 生成
TauriTavern 可导入 zip。

**改动**：

- `kelivo_to_st.py` 增加 `run_conversion(...)` / `ConversionResult`，GUI 与 CLI 共用；
  `convert(...)` 增加进度回调（读取/角色/世界书/预设/对话/打包），CLI 行为保持不变。
- 新增 `hearth_backup_converter.pyw`（Tkinter）：选择备份/输出、用户名、按角色筛选、
  每个角色最多对话、只导角色卡；后台线程转换 + 队列刷新 UI；日志、进度、打开输出目录；
  备份 zip 拖到 exe 上自动填入。
- 新增 `hearth-converter.ico`、`version_info.txt`、`build_gui.bat`；README 增加 GUI 用法和截图。
- 打包为 Windows 单文件 `HearthBackupConverter.exe`（PyInstaller 6.22.3 / Python 3.13）。

**验证**：

- `python -m unittest discover -s tests -v`：2 个用例通过（原端到端 + 新增 `run_conversion`
  进度/产物测试）。
- 用测试夹具生成的小备份跑 GUI 冒烟：角色 1 / 对话 1 / 消息 3 / 世界书 1 / 预设 1，
  输出 zip 生成；日志和状态正常。
- 打包后的 exe 启动验证：窗口、图标、版本信息正常；用 PrintWindow 截图检查布局，
  修正了标题副标题裁切、选项提示截断、日志区高度。
- **未做**：用用户真实新备份跑全量；真机 TauriTavern 导入仍待用户验证。

**产物**：

- 交付目录：`C:\Users\jwz\Desktop\工具\炉边备份转换器\`
  - `HearthBackupConverter.exe`，13,347,818 bytes，sha256
    `e3e9630e3e889371dca6321d0a60442b6310927ef1b204372d20b3617dc652d1`
  - `使用说明.txt`
- 源码：`C:\Users\jwz\dev\kelivo-st-migrator`，本地提交 `e91dfa5`（未 push）
- 界面截图：`kelivo-st-migrator/docs/hearth-backup-converter.png`

#### 2026-10-29 · TauriTavern arm64 包安装失败 → 改用官方 v7a 包

**目标**：用户在手机上安装 TauriTavern 2.4.0 arm64 APK 时，系统提示“安装包无开发者证书”，
需要判断是包签名问题还是机型/安装器问题，并给出可安装的包。

**排查**：

- 本机 `apksigner verify --print-certs` 检查 arm64 包：v2/v3 签名均通过，签名者
  `CN=Darkatse`，证书 SHA-256 `53f6f4dc…0248f8`，不是未签名包；文件 sha256 也与官方
  Release digest 一致。
- 查 TauriTavern issue #327「最新版本安卓无法安装」：vivo 用户同样的报错，维护者确认
  2.2.0/2.3.0 都有 v2 证书，最终**换 armeabi-v7a 包后正常**。
- 结论：优先按已知兼容问题处理，改用官方 32 位 ABI 包，不改签名、不重打包。

**产物**：

- 官方 v7a 包：`C:\Users\jwz\Desktop\工具\apk\TauriTavern-2.4.0-android-armeabi-v7a.apk`
  86,058,179 bytes，sha256
  `a4a28451e76659360f66f343105e0e0bac313a4bf4344964c4744e1804fea6dd`（与官方 digest 一致）
- 签名验证同上：v2/v3 通过，`CN=Darkatse`；`minSdk 26`，`native-code: armeabi-v7a`。

**待办**：

- 用户装 v7a 包；若仍失败，再走 ADB 安装或按机型关闭纯净模式；仍不行才考虑双 ABI
  通用包重签（会改变签名，后续官方包需先卸载）。

#### 2026-10-28 · 转向 TauriTavern + Kelivo 数据迁移器

**目标**：内嵌卡在真机上仍然“显示不全”，用户决定不再继续修 Flutter 内嵌方案，
改用现成的酒馆安卓应用做底座，只要能把 Kelivo 数据搬过去。

**调研结论**：

- **选定 `Darkatse/TauriTavern`**：把 SillyTavern 1.19.0 前端原样保留、后端 Rust/Tauri
  重写的原生壳，Android/桌面都有官方包；前端卡就是酒馆自己的楼层渲染，支持
  JS-Slash-Runner / Tavern-Helper 扩展生态，AGPL-3.0。
- 不选 `Sanitised/ST-android`：真跑 Node 版 ST，但 README 明说扩展未正确支持。
- 不选 `MiaoWuNYA/rikkahub-sillytavern-android`：原生 Kotlin 重实现，前端卡很可能仍是
  同类近似方案，无法保证酒馆级兼容。

**改动**：

- 新建独立工具仓库 `C:\Users\jwz\dev\kelivo-st-migrator`（不属于 Hearth 仓库）：
  `kelivo_to_st.py` 把 Kelivo 备份转成 `data/default-user/...` 的 TauriTavern/SillyTavern
  数据归档。
- 映射：助手/`characterCard.raw` → PNG V2/V3 角色卡（`chara` tEXt）；对话/消息/版本
  → JSONL（`swipes` + `swipe_id`）；消息 `tavern.variables` → 消息顶层 `variables[]`
  （按 swipe 对齐，酒馆助手/MVU 直接读取）；对话变量 → header `chat_metadata.variables`；
  角色变量 → `TavernHelper_characterScriptVariables`；世界书/绑定 → `worlds/*.json` +
  `data.extensions.world`；预设 `raw` → `presets/openai/*.json` 等；助手正则 →
  `extensions.regex_scripts`。
- Hearth 本轮不改 Dart 代码；旧内嵌卡方案保留在分支上，作为回退。

**验证**：

- `python -m unittest discover -s tests -v`：1 个端到端用例通过，覆盖角色卡、swipe、
  消息变量、聊天变量、世界书、预设、正则。
- 用 2026-09-13 的旧 Kelivo 备份实跑：83 助手 / 304 对话 / 49,174 条选中消息
  （51,562 行含版本）；输出 82MB zip，304 个 JSONL 全部逐行 strict parse 通过，
  1,404 条多 swipe 消息，PNG `chara` 全部可解码，聊天目录与角色 stem 全部对齐。
- 官方 Android APK / Windows portable 均用 GitHub Release digest 校验 sha256 通过。
- **未做**：第三方 Windows 二进制在本机启动被权限分类器拦截，未做桌面端导入冒烟；
  真机 TauriTavern 尚未安装/验证。

**产物**：

- TauriTavern Android arm64 官方包：
  `C:\Users\jwz\Desktop\工具\apk\TauriTavern-2.4.0-android-arm64-v8a.apk`
  106,293,132 bytes，sha256
  `4f0d90c746723fccb57ec4bfea1ce229fc168440d1ba07a28b81812815c06fe2`
- TauriTavern Windows portable 官方包（本机测试用，未启动）：
  `C:\Users\jwz\Desktop\工具\apk\TauriTavern-2.4.0-windows-x64-portable.exe`
  sha256 `a03aac59ebc27357f54aedea29d73a000483ad290106693d982006d41f00ceb8`
- 迁移器：`C:\Users\jwz\dev\kelivo-st-migrator`，本地提交 `cbef920`（未 push）
- 旧备份试跑产物：`kelivo-st-migrator/work/kelivo-to-st-test.zip`（82MB，未交付）

**待办**：

- 用户安装官方 TauriTavern APK，装 JS-Slash-Runner，先用一张真实前端卡验证楼层显示。
- 用户从当前 Hearth 导出**新备份**（旧备份没有 2026-10-24 之后的预设/世界书/MVU 数据），
  再跑迁移器；当前 9 月旧备份只能验证聊天/角色搬运。
- 若官方 APK 验证通过、且需要“应用内一键导入”，再 fork TauriTavern 把转换器接进
  Rust 后端；本机尚无 Rust/NDK，fork 构建是下一步独立工作。

#### 2026-10-27 · 前端卡内嵌版（去面板）

**目标**：底部面板方案有三宗罪：聊天正文仍显示原始 HTML、面板要占大半屏才能看全、
加载要十几到几十秒。改为把卡片直接放进对应的助手消息楼层，正文不再出现卡源码。

**改动**：

- `ChatMessageWidget`：助手可见文本先套助手 + 预设 `visualOnly` 正则（带楼层深度），
  再用 `TavernCardExtractor.extractDisplay` 剥离卡 fence，在消息内渲染 `TavernInlineCard`；
  流式期间先隐藏半截 `<SUOT>`，避免原文闪现。抽卡结果按“消息 id + 内容”缓存。
- 新增 `TavernInlineCard`：**每个可见卡一个 WebView**，滚出缓存窗口即销毁；滚动停止
  140ms 后才创建，避免快速滑动时批量起 WebView。卡片把自然高度报到 Dart，
  列表用该高度估算/失效行高；最高占屏 85%，超出时卡内滚动。每张卡独立 bridge，
  变量快照共享；MVU 回填完成后只重载一次。
- 控制器：多 WebView bridge 注册表；`buildCardHtml` 按需加载库（真实预设这张卡
  一个库都不用，只注入 shim）；注入状态去掉 `swipes`；MVU 回填改为首屏之后异步执行，
  并对没有 `<SUOT>`/`<UpdateVariable>` 的楼层先做 cheap skip。
- 去掉 `TavernPanel` / `TavernWebView` / 全屏页与输入框上方预留高度；设置页删掉面板高度滑杆。
- 选项卡“仅填入”模式：shim 把隐藏输入框的 `input/change` 转成 `composer.fill`，
  HomePage 写入可见输入框；同一张卡的 bridge 消息串行处理，保证先填后发。

**验证**：

- 真实预设：11 条正则 → 1 条视觉规则 → 1 张 22.4KB 卡；`detectLibraries` 结果为空，
  页内只需 shim + 卡，不再解析 600KB 全量库。
- Chrome 离屏验证（用自造的两行选项）：卡渲染出 2 个选项、高度 269px；点击选项后
  隐藏输入框拿到文本；“直接发送”开启时调用顺序为 `composer.fill` ×2 → `composer.send`。
- `flutter test`：tavern + 预设正则 + 消息列表相关 **68 passed**；`dart analyze --fatal-infos`
  改动目录 **No issues found**。全量聊天组件测试里 `structured image restores viewer`
  仍失败（点图被 overlay 挡住），该路径不在本次改动内，未处理。
- APK：28.7MB，arm64，包名/标签/关键 `.so`/16KB zipalign 通过；AOT 含
  `TavernInlineCard` / `TavernCardDisplay` / `detectLibraries` / `TavernHeight`。

**产物**：

- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- 复制到 `C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-inline-cards-2026-10-27-arm64.apk`
- 30,144,749 bytes，sha256
  `ae760c03a3cfaa6eb46c23d340375d847254bf8b847605842b451670a9804ffd`

**提交**：`7676e200 feat(tavern): render frontend cards inline in message floors`；
`0eae5042 fix(tavern): mirror card option clicks into the chat composer`；
`40cefb44 fix(tavern): gate inline cards to the controller's conversation`；
`57deba13 fix(tavern): make inline card readiness conversation-safe`；
`2948144a fix(tavern): avoid raw-card flashes and spurious reloads`。未 push。

**限制 / 待真机确认**：

- 每张可见卡是独立 WebView，滚回历史楼层会重新加载（本地页，通常几百毫秒）；
  卡内 JS 局部状态不跨滚动保留。
- 卡片区域吃掉触摸；已加“内容不滚动时把纵向拖动转发给聊天列表”的兜底，真机需确认手感。
- 跨卡 `initializeGlobal` / 共享全局对象不等价于酒馆单页多 iframe；复杂脚本库卡仍属 P2。
- 长聊天里一次挂多张卡的内存需真机观察；如吃紧再加活跃卡上限/截图占位。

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
- 卡片**内嵌在对应助手消息的楼层里**，自然高度随聊天滚动；设置、变量查看、日志。
- 可见卡各用一个 WebView，滚出缓存窗口即销毁；不做“整个聊天改网页渲染”。

不做（P1）：

- JS-Slash-Runner 的脚本库、用户脚本事件/按钮。
- 完整 `generate` / `generateRaw` / 完整 `triggerSlash`。
- 世界书/预设写入 API。
- 跨卡共享 `initializeGlobal` 的完整酒馆单页语义。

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
export JAVA_HOME='D:\360Downloads\Java_JDK21'
export ANDROID_HOME='C:\Users\jwz\android-sdk'
export ANDROID_SDK_ROOT='C:\Users\jwz\android-sdk'
export PATH="/c/Users/jwz/kelivo-pybin:$PATH"
```

### 11.3 常用

```bash
cd /c/Users/jwz/dev/hearth/app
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
| 方便路径 | `C:\Users\jwz\Desktop\工具\apk\hearth-1.2.6-inline-cards-2026-10-27-arm64.apk` |
| 大小 | 28.7MB（30,144,749 bytes） |
| sha256 | `ae760c03a3cfaa6eb46c23d340375d847254bf8b847605842b451670a9804ffd` |
| 包名 | `io.github.opws24.hearth` |
| 版本 | 1.2.6（arm64 versionCode 2073） |
| 其他 ABI | `app-armeabi-v7a-release.apk` 28.9MB、`app-x86_64-release.apk` 29.4MB |

---

## 13. 已知限制 / 坑

### 13.1 功能限制

1. **真机 E2E 未做**：没有设备；内嵌卡渲染、滚动手感、长聊天内存只经过单元测试、
   Chrome 离屏验证和构建验证。
2. **依赖 CDN 的卡**：部分卡 `import` `testingcf.jsdelivr.net` 的 Pinia/async-wait-until；
   本机 curl 访问该域名失败，手机网络未验证。P1 不拦截 CDN。
3. **`injectPrompts` 只存不拼**：存在 `conversation.extras['tavern.injections']`，生成时没有
   拼进请求。
4. **编辑消息不级联**：只重算该楼 MVU，不改后续楼层。
5. **历史卡按需重载**：每张可见卡是一个 WebView；滚出列表缓存窗口后销毁，滚回来重新加载。
   卡内局部 JS 状态不跨滚动保留。
6. **卡区域吃触摸**：内容不滚动时会把纵向拖动转发给聊天列表（兜底），但手感需真机确认；
   卡内本身可滚动时不转发。
7. **桌面端不内嵌卡**：Windows/Linux 的 WebView 栈不同，开关禁用，聊天保持原始 HTML。
8. **不保证所有 JSR 卡**：P1 不执行任意用户脚本；跨卡 `initializeGlobal`、依赖完整
   TavernHelper 表面或 ST DOM 的卡可能报错。

### 13.2 构建 / 环境坑

1. **不要装错包**：`com.psyche.kelivo` / 标签 `Kelivo` 的旧包没有前端卡；Hearth 是独立
   applicationId，不会覆盖旧 Kelivo。装完桌面应出现「炉边 / Hearth」。
2. **卡片不在正文时先看诊断**：设置 → 酒馆前端 → 诊断应显示已启用、生效预设、
   正则条数、卡片数、最新回复是否含 `<SUOT>`。卡片数为 0 时按提示查预设绑定/原始 JSON。
3. `sqlite3` 必须保持 `3.5.2`。
4. 每次构建确认 `android/app/src/main/jniLibs/<abi>/` 有
   `libsuper_native_extensions.so` 和 `libirondash_engine_context_native.so`；否则可能黑屏。
5. `android/gradle.properties`、`linux/macos/windows` generated plugin 文件有本地改动，
   不要盲目 checkout。
6. `analysis_options.yaml` 有本地改动（排除 platform 目录），未提交。
7. 卡检测要求 fenced `html/htm/rawhtml/raw_html` 且含 `<body>` / `</body>`；裸 fence
   只要含 `<body>` 也接受；未闭合 fence 不渲染（流式安全）。
8. 一个 `WebViewController` 只能挂一个 `WebViewWidget`；内嵌卡每个可见卡各建一个 controller，
   行销毁时解绑 bridge 并加载 `about:blank`。
9. `TavernPanelController` 初次 refresh 用微任务延后，避免 build 期间 notify。
10. 卡片高度由页内 `TavernHeight` 通道回传；列表用它更新估算并 `invalidateExtent`。
    改高度脚本时不要再把 `documentElement.scrollHeight` 算进去，否则短卡会被视口高度卡住。
11. 变量宏逐轮变化：放前缀会破坏缓存；设置页只提示，不做隐式改位置。

---

## 14. Git 状态

### 14.1 本分支关键提交

```
2948144a fix(tavern): avoid raw-card flashes and spurious reloads
57deba13 fix(tavern): make inline card readiness conversation-safe
40cefb44 fix(tavern): gate inline cards to the controller's conversation
0eae5042 fix(tavern): mirror card option clicks into the chat composer
7676e200 feat(tavern): render frontend cards inline in message floors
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
3. 看设置页「诊断」：应显示已启用、生效预设、正则 10/1、卡片数 > 0、
   最新回复含 `<SUOT>`。若卡片数为 0，按提示处理：
   - 预设“未绑定” → 到提示词预设里启用/绑定；
   - 正则 0/0 → 预设没有带 `regex_scripts`，重新导入原始 JSON。
4. 打开带选项卡/状态栏的聊天：
   - 卡片直接出现在对应助手消息下方，正文里的卡 fence/`<SUOT>` 消失；卡片高度随内容，
     不再固定 240px。这份预设的视觉规则不限深度，旧楼层也会各有一张。
     `行动选项2` 是 prompt-only，只影响发给模型的旧楼。
   - 点选项 → “直接发送”开启时作为用户消息发送；关闭时填入可见输入框。
   - 向上滚出缓存再滚回，卡会短暂重载；属预期。
   - MVU 数字变化、重启/切会话后仍保留。
5. 100+ 楼滚动，观察是否有 OOM/明显卡顿；卡内拖动和聊天滚动的起手区域是否顺手。
6. 看设置页运行日志：`[inline]` 行有 HTML 字节数和构建毫秒数；有报错按卡缺的 API 补 shim。
7. 若卡片仍不出现：把诊断区数值和运行日志发回来，按 `[refresh]` 那一行定位。

### 后续 P1 打磨

- `injectPrompts` 拼到请求尾部（与预设 tail 一致，避免破坏前缀缓存）。
- 变量查看器支持编辑。
- CDN 依赖卡的处理（本地化 Pinia/async-wait-until 或资源拦截）。
- 真机确认后按需加“同时活跃卡上限”或静态截图占位，控制长聊天内存。
- 清理已不再使用的面板 l10n 键（`tavernPanel*`、`tavernSettingsHeight`）。

### M6（单独 lean 分支）

- 删 workspace/终端/skills、MCP/工具调用、桌面端。
- 不要和 P1 混提交，上游合并会更疼。

---

## 16. 决策日志

| 决策 | 原因 |
| --- | --- |
| 可见卡各一个 WebView，滚出即销毁 | 酒馆本体是网页，能在一条消息里塞 iframe；Flutter 原生列表无法把一张 WebView 切成多块。折中是只为可见卡建 WebView，并用共享 Dart 状态维持变量一致 |
| 卡片自然高度、85% 屏高封顶 | 固定面板高度会截断长卡；让高度进入消息流，超屏再卡内滚动 |
| 自己写 shim，不搬 JSR | JSR 是前端运行时依赖 ST DOM/100+ API，且许可证不兼容 |
| MVU 用 Dart 原生核心 | 不执行上游 bundle；只实现卡实际需要的命令子集 |
| 变量用 extras + entity rows | 不新增 schema；备份/同步自动覆盖 |
| 变量宏不自动挪位置 | 前缀内容逐轮变化会破坏前缀缓存；取舍交给用户 |
| 预设正则只在抽卡前应用 visual | 保持消息原文不变；和酒馆 `markdownOnly` 语义一致 |
| 深度规则在抽卡前计算 | 酒馆的 `minDepth/maxDepth` 依赖“距离最新楼层”，不能用全局规则一把套 |
| `composer.send` 而不是完整 `generate` | 只是为了选项卡把选中文本发出去；不打开完整生成 API 的口子 |
| 保留 Dart 包名 / 换 applicationId | 包名改动会波及全项目 import；applicationId 决定安装身份和数据沙盒 |
| 保留 `psyche.kelivo` scheme / App Group | 与安装包名解耦，改了对用户没有收益，反而可能破坏 OAuth/签名 |

---

## 17. 上下文被压缩后，先读这里

- **先读 §0.1 最新一条迭代日志**，再看 §0 的一分钟接手。
- 当前状态：**P1 + M0 + 更名 + 预设正则 + 预设绑定/诊断 + 卡片内嵌已完成，APK 已出，
  未推送，等真机验收。**
- 当前要验证的场景：装对「炉边」包 → 启用前端卡并绑定预设 → 诊断区卡片数 > 0 →
  助手消息下方直接出现选项卡（正文无 HTML）→ 点选项发送/填入可见输入框。
- 改代码前先看：`lib/core/tavern/providers/tavern_panel_controller.dart`、
  `lib/features/tavern/widgets/tavern_inline_card.dart`、
  `lib/features/chat/widgets/chat_message_widget.dart`、
  `lib/features/home/widgets/message_list_view.dart`、
  `lib/core/services/sillytavern/character_card_mapping.dart`、
  `assets/tavern/shim.js`、`lib/utils/assistant_regex.dart`。
- 出包前确认三件事：`sqlite3 3.5.2`、cargokit 两个 `.so`、`flutter gen-l10n` 已跑。
- **不要**在未询问用户时 push；**不要**盲目 revert 本机 gradle/generated 文件；
  **不要**复制 JS-Slash-Runner 源码。
- 更细的 P1 交接：`docs/tavern-p1-progress.md`。
