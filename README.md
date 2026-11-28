# LearnHarness 界面汉化（中文）

给 [LearnHarness](https://github.com/amosblomqvist/learnharness) **0.7.0** 加中文界面（0.6.x 同样可用）。**不修改任何安装文件**，纯运行时注入，随时可恢复英文。

中文界面效果：

![首页](preview-home.png)
![设置](preview-settings.png)

> **English:** A runtime Chinese localization patch for LearnHarness 0.6.x / 0.7.0. The app ships no i18n at all (no i18n dependency, zero Chinese strings in its front-end source, `lang="en"` hard-coded), so this project injects an exact-match translation dictionary plus a small rule engine over the DevTools protocol. No files inside the app are modified.

---

## 为什么需要它

LearnHarness 本身**没有界面语言功能**——这一点容易误会：

- `package.json` 里没有任何 i18n 依赖（`next-intl` / `i18next` / `react-intl` 全无）
- 前端源文件里没有任何中文文案（采集时统计 446 个文件，含中文字符的文件数 = **0**）
- `app/layout.tsx` 直接写死 `<html lang="en">`
- 设置里那个 `Language` 是**语音识别语言**（传给 Deepgram 的 `language=` 参数），跟界面无关

所以中文界面只能靠外部注入实现。

## 快速开始

1. 下载或克隆本仓库到任意目录（路径别含空格以外的怪字符即可）
2. 双击 **`start-zh.cmd`**
3. 窗口会打印 `✔ 汉化成功，界面已切换为中文（词条 N 条）`，然后**自行关闭**——汉化已在后台运行
4. 之后窗口关不关都不影响汉化；要停止请双击 **`stop-zh.cmd`**

> 同一时间只允许一个汉化实例（否则旧词表会覆盖新词表）。重复启动时会提示“已有一个汉化实例在运行”，此时：
> - 想找那个窗口：任务栏里标题为「LearnHarness 界面汉化」的那个；
> - 想重启：双击 **`stop-zh.cmd`**（只结束注入器，不动应用），再运行 `start-zh.cmd`。

如果 LearnHarness 已经开着，请先**完整退出**（含右下角托盘图标），再用本启动器启动——调试端口只能在启动时打开。

> 需要 Windows + PowerShell 5.1（系统自带）。**不需要安装 Node.js**。

## 原理

1. 以 `--remote-debugging-port=9333` 启动 LearnHarness（通过 WMI 创建进程，不绑定控制台窗口）
2. 用 .NET `ClientWebSocket` 直连 DevTools 协议，先 `Page.enable`，再 `Page.addScriptToEvaluateOnNewDocument` + `Runtime.evaluate` 注入替换脚本
3. 替换策略是**精确整串匹配**：只有整段文本（或 `placeholder` / `title` / `aria-label` / `alt` / `data-placeholder`）与词表完全一致才替换
4. 刻意跳过 `pre` / `code` / `textarea` / `input` / `contenteditable`——**聊天内容、代码块、你自己输入的文字一个字都不会动**（正文容器整体跳过，仅其中的按钮文案例外）
5. `MutationObserver` 跟随 React 重渲染；脚本幂等（中文不会二次命中词表）
6. 页面刷新、窗口重开都会自动重新注入

## 自定义词表

`dict.zh.json` 是唯一需要维护的文件：

- `strings`：英文原文 → 中文。匹配**忽略大小写和多余空白**，所以 `Your thinking` 和 `YOUR THINKING` 只需写一条（写两条会让 PowerShell 报"重复键"）。
- `rules`：正则规则，处理带数字的句子，例如 `^(\d+) sessions?$` → `$1 个会话`。
- `composites`：整元素级规则。有些文案被 React 拆成多个文本节点（`10` + `message` + `s` + `unextracted`），逐节点永远匹配不上；这里的正则作用于**整个叶子元素**的合并文本，例如
  `^([\d.]+k?)\s*tok uncovered$` → `$1 tok 未覆盖`。

改完重开启动器即可。看到漏翻的英文，把原文（一字不差）填进 `strings` 就行；遇到"数字 + 复数单词"被拆开的情况，用 `composites`。

## 停止 / 卸载

- **停止汉化**：双击 **`stop-zh.cmd`**。它会结束后台注入器，**并自动刷新窗口**，界面立刻回到英文。
  （原理说明：停止注入本身不会回滚已翻译的界面，必须刷新页面才回英文——`stop-zh` 已经替你做了这一步。）
- **彻底移除**：删掉整个文件夹。没有注册表写入，没有改动应用目录任何文件。

## 已验证（2026-11-22，LearnHarness 0.7.0 / Chromium 152 / Windows 11）

| 验证项 | 结果 |
|---|---|
| 首页 + 图谱外观面板 + 设置 10 个分区 + 插件面板 + 后台代理浮层 | 通过，540 条词目生效，无截断错位 |
| 会话右键菜单（重命名 / 导出 / 未覆盖 / 未抽取） | 通过（含被 React 拆成 4 个节点的计数行） |
| 属性类文案（输入框占位、aria-label） | 通过，挂载后写入的占位符也会翻译 |
| 页面 `Ctrl+R` 刷新后仍为中文 | 通过 |
| 关掉启动器窗口后应用是否存活 | 存活，不被连带退出 |
| 停止注入后刷新是否恢复英文 | 恢复（`stop-zh.cmd` 自动完成） |
| 是否改动应用安装目录 | 0 个文件 |

## 已知限制

- **品牌名、主题名、文件路径、颜色值不翻译**：`Catppuccin Latte`、`Deepgram`、`#e6e9ef`、`teacher/20-teaching.md` 等保留原文，属于有意为之。
- 汉化只在启动器进程存活期间有效。
- 词表按 LearnHarness 0.7.0 的界面采集（首页 / 图谱外观 / 设置 10 个分区 / 插件面板 / 后台代理浮层，共 540 条）。应用升级后可能需要补新文案。
- **知识图谱里的命题正文（节点卡片的 `statement`）属于数据，不属于界面**，不会被汉化替换。它由模型根据你的材料生成并存在 `%APPDATA%\LearnHarness\data\graph\nodes.jsonl`。想要中文，只有两条路：
  1. 让模型用中文生成（在会话里要求「命题用中文写」）；
  2. 事后批量翻译该文件（**先备份**；节点 `id` 不要动，否则图谱连线会断）。
- 仅支持 Windows。

## AI 兜底（实验性，默认关闭）

`ai.zh.json` 里 `enabled: true` 可开启：词表没命中的界面文字会排队交给 DeepSeek 翻译，结果缓存在 `ai-cache.zh.json`。

```json
{ "enabled": false, "model": "deepseek-chat", "endpoint": "https://api.deepseek.com/chat/completions" }
```

- 密钥取自环境变量 `DEEPSEEK_API_KEY`（用户级或进程级），不写进任何文件。
- 只对**界面上出现的英文**生效（跳过聊天正文、代码块）；因为每次新文本都要联网，会持续产生极小的 API 费用。
- 已知问题：被 React 完全接管的文本（如节点卡片）会被反复重渲染覆盖，可能造成重复请求，因此默认关闭。


## 排错

| 现象 | 处理 |
|---|---|
| 提示"调试端口 60 秒内未就绪" | 应用已在运行但没开调试端口。完整退出（含托盘）后重试 |
| 日志出现"注入脚本报错" | 打开 `injector.log`，通常是词表里某条正则写坏了 |
| 词表解析失败 | 同一个英文键写了两遍，或 JSON 少了逗号 |
| 界面部分英文 | 该文案不在词表里，按原文补一条 |
| 提示“已有一个汉化实例在运行” | 先双击 `stop-zh.cmd` 停掉旧实例，再启动；旧实例未退出时新词表不会生效 |

## 免责声明

本项目为第三方本地化补丁，**与 LearnHarness 作者无关**，未获其授权或背书。它不包含、不修改、不重新分发 LearnHarness 的任何代码或资源，仅在运行时替换界面文字，所有改动可随时撤销。请支持原项目。

## 许可证

[MIT](LICENSE)
