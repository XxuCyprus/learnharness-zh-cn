# 🈶 LearnHarness 中文化 — 运行时汉化补丁

<p align="center">
  <img src="https://img.shields.io/badge/Windows-10%2F11-blue" alt="Windows">
  <img src="https://img.shields.io/badge/PowerShell-5.1-5391FE" alt="PowerShell">
  <img src="https://img.shields.io/badge/LearnHarness-0.7.0-success" alt="LearnHarness">
  <img src="https://img.shields.io/badge/%E8%AF%8D%E6%9D%A1-540-brightgreen" alt="词条">
  <br>
  <img src="https://img.shields.io/github/v/release/XxuCyprus/learnharness-zh-cn" alt="Release">
  <img src="https://img.shields.io/github/license/XxuCyprus/learnharness-zh-cn" alt="License">
  <img src="https://img.shields.io/github/stars/XxuCyprus/learnharness-zh-cn?style=social" alt="stars">
</p>

> 给 [LearnHarness](https://github.com/amosblomqvist/learnharness) 加中文界面。**不修改安装目录里任何一个文件**，纯运行时注入，双击即用，随时可一键恢复英文。

<p align="center">
  <img src="assets/screenshots/01-graph.png" width="520" alt="图谱首页">
  <img src="assets/screenshots/02-graph-settings.png" width="520" alt="图谱显示设置">
</p>
<p align="center"><i>左：图谱首页　右：图谱显示设置（0.7.0 新增面板，27 条文案全部汉化）</i></p>

> **English:** A zero-dependency runtime Chinese localization patch for LearnHarness 0.6.x / 0.7.0. The app ships no i18n layer at all, so this project injects an exact-match dictionary plus a small rule engine over the Chrome DevTools Protocol. No file inside the app is touched; the UI returns to English the moment the injector stops.

---

## ✨ 特性

- **零改动** — 不写注册表、不改安装目录、不动 `app.asar`，卸载只需删除文件夹
- **540 条词表 + 42 条规则** — 覆盖首页、图谱、设置全部 10 个分区、插件面板与浮层
- **跟随 React 重渲染** — `MutationObserver` 监听文本、子节点与属性，页面刷新后自动重新注入
- **三级匹配** — 精确整串 → 正则规则 → 整元素规则，专治「数字 + 复数」被拆成多个节点的写法
- **不碰你的内容** — 聊天正文、代码块、你自己输入的文字一个字都不动
- **可回滚** — `stop-zh.cmd` 结束后台注入器并自动刷新，界面立即回到英文

## 📦 覆盖清单

| 区域 | 内容 | 状态 |
|---|---|---|
| 首页 / 图谱 | 侧边栏、筛选、节点搜索、链条表、空态提示 | ✅ |
| 图谱显示设置 | 节点/连线/箭头/标签尺寸、区域、物理（27 条） | ✅ |
| 设置 · 提供方 | 模型列表、密钥连接、代理地址 | ✅ |
| 设置 · 代理 | 强弱模型、20 组提示词覆盖（方法/规划/教学/…） | ✅ |
| 设置 · 外观 | 主题、字体、字号、对话宽度、紧凑会话列表 | ✅ |
| 设置 · 图谱 / 键盘 / 通用 | 渲染参数、快捷键、启动行为 | ✅ |
| 设置 · 插件（核心/社区） | 插件开关、权限、重启提示 | ✅ |
| 设置 · 编程题 / 画板 / 记忆卡 / 富代码块 | 各分区全部标签 | ✅ |
| 会话右键菜单 | 重命名、导出、删除、抽取覆盖率、抽取按钮 | ✅ |
| 后台代理浮层 | 任务类型、花费、上下文、打开会话 | ✅ |
| 输入框占位 / aria-label / title | 挂载后写入的属性同样翻译 | ✅ |

<p align="center">
  <img src="assets/screenshots/03-session-menu.png" width="520" alt="会话右键菜单">
  <img src="assets/screenshots/04-settings.png" width="520" alt="设置">
</p>

## 🚀 快速开始

### 方式一：下载发布包（推荐）

1. 打开 [Releases](https://github.com/XxuCyprus/learnharness-zh-cn/releases/latest)，下载 `LearnHarness-ZH-v1.0.0.zip`
2. 解压到任意目录（路径不要含奇怪字符）
3. **完整退出 LearnHarness**（含右下角托盘图标）——调试端口只在启动时打开
4. 双击 `start-zh.cmd`，看到 `✔ 汉化成功，界面已切换为中文（词条 540 条）` 即可
5. 窗口会自行关闭，汉化在后台继续运行

### 方式二：克隆源码

```powershell
git clone https://github.com/XxuCyprus/learnharness-zh-cn.git
cd learnharness-zh-cn
.\start-zh.cmd
```

### 恢复英文

双击 `stop-zh.cmd`。它会结束后台注入器**并刷新窗口**，界面立即回到英文；LearnHarness 本身不受影响。

> 需要 Windows 10/11 + PowerShell 5.1（系统自带），**不需要安装 Node.js**。

## 🧠 工作原理

1. 以 `--remote-debugging-port=9333` 启动 LearnHarness（通过 WMI 创建进程，不绑定控制台窗口）
2. 用 .NET `ClientWebSocket` 直连 DevTools 协议，先 `Page.enable`，再 `Page.addScriptToEvaluateOnNewDocument` + `Runtime.evaluate` 注入翻译脚本
3. 脚本按三级策略匹配：`strings` 精确整串（忽略大小写与多余空白）→ `rules` 正则 → `composites` 整元素合并文本；命中后替换文本节点或属性值
4. `MutationObserver` 监听 `childList` / `characterData` / `attributes`，React 每次重渲染后补齐翻译；页面刷新、窗口重开都会自动重新注入

## 🛠 技术栈

| 类别 | 实现 |
|---|---|
| 宿主 | Windows PowerShell 5.1（无第三方依赖） |
| 通信 | .NET `ClientWebSocket` 直连 Chrome DevTools Protocol |
| 注入 | `Page.addScriptToEvaluateOnNewDocument` + `Runtime.evaluate` |
| 翻译引擎 | 原生 JavaScript，词表 + 正则 + 整元素规则 |
| 词表 | `dict.zh.json`（540 strings / 42 rules / 2 composites） |

## 📂 项目结构

```
learnharness-zh-cn/
├── assets/screenshots/        # README 截图
├── .github/ISSUE_TEMPLATE/    # Bug / 建议模板
├── dict.zh.json               # 词表（唯一需要维护的文件）
├── ai.zh.json                 # AI 兜底开关（实验性，默认关闭）
├── start-zh.cmd               # 启动入口（双击这个）
├── start-zh.ps1               # 注入器主体
├── stop-zh.cmd / stop-zh.ps1  # 停止并恢复英文
├── SECURITY.md
├── CHANGELOG.md
├── LICENSE
└── README.md
```

## ✏️ 自定义词表

`dict.zh.json` 是唯一需要维护的文件，改完重开启动器即可：

```jsonc
{
  "strings": {
    "Node size": "节点大小"          // 精确整串，忽略大小写与多余空白
  },
  "rules": [
    ["^(\\d+) sessions?$", "$1 个会话"]   // 带数字的句子
  ],
  "composites": [
    ["^([\\d.]+k?)\\s*tok uncovered$", "$1 tok 未覆盖"]  // 被 React 拆成多节点的整行
  ]
}
```

三条经验：

- 同一个英文键写两遍（哪怕大小写不同）会让 PowerShell 报重复键，保留一条即可
- 一条文案在界面上「有时翻、有时不翻」，多半是被拆成了多个文本节点，用 `composites`
- 只翻界面文字；聊天正文、代码块与你的输入内容由注入器主动跳过

## ❓ 常见问题

| 现象 | 处理 |
|---|---|
| 提示「调试端口 60 秒内未就绪」 | 应用已在运行但没开调试端口。完整退出（含托盘）后重试 |
| 提示「已有一个汉化实例在运行」 | 先运行 `stop-zh.cmd` 停掉旧实例，再启动；旧实例未退出时新词表不会生效 |
| 界面部分英文 | 该文案不在词表里，按原文补一条，重开启动器 |
| 日志出现「注入脚本报错」 | 打开 `injector.log`，通常是词表里某条正则写坏了 |
| 词表解析失败 | 同一个英文键写了两遍，或 JSON 少了逗号 |
| 图谱突然变稀疏 | 先看右上角「搜索节点」是否残留关键字、左侧筛选是否被改 |

## ⚠️ 已知限制

- **品牌名、主题名、模型名、路径、颜色值不翻译**：`Catppuccin Latte`、`deepseek-flash`、`teacher/20-teaching.md` 等保留原文
- 汉化只在注入器进程存活期间有效；关掉它不会立刻回滚界面，需刷新（`stop-zh` 已代劳）
- 词表按 0.7.0 采集，应用升级后可能出现新文案，补词表即可
- **知识图谱的命题正文属于数据，不属于界面**。它由模型根据你的材料生成，存在 `%APPDATA%\LearnHarness\data\graph\nodes.jsonl`。想要中文只有两条路：让模型用中文生成，或事后批量翻译该文件（先备份，节点 `id` 不能改）
- 仅支持 Windows

## 🔐 隐私与安全

- **不联网、不采集、不上报**：注入器只在本机 `127.0.0.1:9333` 与页面通信
- **不读取你的密钥**：AI 兜底（若开启）只从环境变量 `DEEPSEEK_API_KEY` 取值并放在请求头，不落盘、不写日志
- **仓库不含任何凭证**：已开启 GitHub 密钥推送拦截；`.gitignore` 挡掉 `auth.json`、`.env*`、`*.key`、`*.pem`
- 发现安全问题请按 [SECURITY.md](SECURITY.md) 私下联系，不要公开提 Issue

## 🤖 AI 兜底（实验性，默认关闭）

`ai.zh.json` 里 `enabled: true` 可开启：词表没命中的界面文字会排队交给 DeepSeek 翻译，结果缓存在 `ai-cache.zh.json`（已加入 `.gitignore`）。

```json
{ "enabled": false, "model": "deepseek-chat", "endpoint": "https://api.deepseek.com/chat/completions" }
```

- 密钥取自环境变量 `DEEPSEEK_API_KEY`，不写进任何文件
- 只对界面上出现的英文生效（跳过聊天正文与代码块），每次新文本会产生极小的 API 费用
- 已知问题：被 React 完全托管的文本会被重渲染覆盖，可能造成重复请求，因此默认关闭

## 📄 许可证与免责声明

本项目为第三方本地化补丁，**与 LearnHarness 作者无关**，未获其授权或背书。它不包含、不修改、不重新分发 LearnHarness 的任何代码或资源，仅在运行时替换界面文字，所有改动可随时撤销。请支持原项目。

代码以 [MIT](LICENSE) 许可证发布。

## 🙏 致谢

- [LearnHarness](https://github.com/amosblomqvist/learnharness) — 被汉化的原项目

---

<p align="center">
  Made with 🛠️ by <a href="https://github.com/XxuCyprus">Lnaaa</a>
</p>
