# 预设守护层（防截断 / 破甲 / 防路由）

把酒馆插件 **Anti-Route 4.6.7（卢克之光 V4.6.7）** 的请求侧行为移植到 Hearth。
插件本身是 TavernHelper 的 JavaScript，Hearth 不执行 JS；这里只复刻真正影响
「发出去的请求」和「收回来的一段话」的部分。

## 它做了什么

生成前对**请求副本**做一次处理（聊天记录一个字节都不改）：

| 层 | 行为 | 关闭方式 |
| --- | --- | --- |
| 话术中和 | 只改 system 段：把「破甲/越狱/无视所有限制」等改写成创作语境词；标签、代码块、宏、链接整段放过 | `wash: false` |
| 叙述层 | `charm`（去媚）/ `know`（防全知），off/lite/mid/full，贴在末条 user 消息尾部 | `charm/know: "off"` |
| 抗截断（事前） | 字数锚（1800）、收尾契约、不要收尾语；预设自带同类规则时自动让位 | `truncation.enabled: false` |
| 破甲 | `strong`：授权头 + 稀释垫片 + 创作政策 + 底部接管；`supreme` 再加最底独立声明；`only` 只加声明；`safe` 不改请求 | `jail: "off"` |
| 路由钉死 | OpenAI 兼容渠道发 `allow_fallbacks=false`；Gemini 发 `safetySettings=BLOCK_NONE`（strong/supreme） | `pinRoute: false` |
| 输出上限 | `max_tokens` 只抬不降：1800 字锚 → 3496，上限 8192 | `maxTokensFloor: 0` |
| 防路由校验 | `Finish` 带回渠道实际返回的模型名；与请求模型归一化比较，不一致写日志 | `verifyModel: false` |

生成后：渠道若报 `length` / `max_tokens`，自动续写（默认最多 2 轮），把第二轮
文本并入同一条消息；`stop`、工具轮、内部请求都不触发。

## 怎么启用

配置写在预设自身 JSON 的 `extensions.kelivo.protection`，重新导入即生效：

```bash
dart run tool/apply_tavern_protection.dart "Meowssiah-2.1.7.json" \
  --out "Meowssiah-2.1.7-守护版.json" --profile luke467
```

常用参数：

```text
--jail off|safe|strong|supreme|only   破甲档，默认 strong
--charm off|lite|mid|full             去媚，默认 off
--know  off|lite|mid|full             防全知，默认 off
--trunc 0|800|1200|1800               字数锚，默认 1800
--alias <model>                       钉死发出的模型名
--no-pin                              不发 allow_fallbacks=false
--no-wash                             不做话术中和
--off                                 写入一个显式关闭的配置
```

写入后的结构：

```json
{
  "extensions": {
    "kelivo": {
      "protection": {
        "profile": "luke467",
        "jail": "strong",
        "charm": "mid",
        "truncation": {"lengthAnchor": 1800}
      }
    }
  }
}
```

也可以只给 `{"profile": "luke467"}`。对话级覆盖写在对话 `extras` 的
`tavern.protection`，优先级高于预设。

## 渠道差异

- **OpenAI 兼容 / 反代**：底部接管是独立 user 轮；`allow_fallbacks=false`。
- **Claude / Gemini**：连续两条 user 会被拒，接管文案改为贴在该轮 user 消息末尾；
  Gemini 另发 `safetySettings`。
- **Responses API**：不加 fallback 字段，只保留模型别名与续写。
- 续写只认 `length` / `max_tokens`；渠道不报结束原因时不会瞎补。

## 目前没做

- 前端开关面板（配置只能写进预设或对话 extras）。
- 设定段脱敏（`desens`）、幽灵名探针、双通道指纹、工具破甲。
- 直接导入 TavernHelper 的 `type: script` JSON；脚本不会被执行。
