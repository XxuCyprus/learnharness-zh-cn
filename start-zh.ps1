param([switch]$Background)

# LearnHarness 界面汉化启动器（零依赖：PowerShell 5.1 + .NET ClientWebSocket）
#
# 工作方式：
#   1) 本脚本默认是“前台监督者”：启动应用 → 拉起后台注入器 → 确认接入 → 打印结果后自行退出
#   2) 后台注入器（-Background）常驻，连 DevTools 协议注入译文，页面刷新/重开自动重注入
# 不修改任何安装文件；停止汉化请运行 stop-zh.cmd（关闭本窗口不再影响汉化）。

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Port = 9333
$Here = $PSScriptRoot
$Exe  = Join-Path $env:LOCALAPPDATA "Programs\learnharness\LearnHarness.exe"
$DictFile = Join-Path $Here "dict.zh.json"
$LogFile  = Join-Path $Here "injector.log"
$LockFile = Join-Path $Here "injector.lock"

function Write-Log {
    param([string]$Message)
    $line = "[汉化] {0} {1}" -f (Get-Date -Format "HH:mm:ss"), $Message
    try { Add-Content -LiteralPath $LogFile -Value $line -Encoding UTF8 } catch {}
    try { Write-Host $line } catch {}
}

Write-Host ""
Write-Host "  LearnHarness 界面汉化" -ForegroundColor Cyan
Write-Host "  --------------------" -ForegroundColor DarkGray

if (-not (Test-Path $Exe)) {
    Write-Host "  找不到 LearnHarness：$Exe" -ForegroundColor Red
    Write-Host "  请确认应用已安装（默认位置 %LOCALAPPDATA%\Programs\learnharness）。" -ForegroundColor Red
    try { Read-Host "  按回车退出" } catch {}
    exit 1
}
if (-not (Test-Path $DictFile)) {
    Write-Host "  找不到词表：$DictFile" -ForegroundColor Red
    try { Read-Host "  按回车退出" } catch {}
    exit 1
}

# ── 前台监督者：拉起应用 + 后台注入器，确认成功后自行退出 ──────────────────
if (-not $Background) {
    $busy = $false
    try {
        $fs = [System.IO.File]::Open($LockFile, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
        $fs.Close()
    } catch { $busy = $true }

    if ($busy) {
        Write-Host "  已有一个汉化实例在后台运行，本次无需重复启动。" -ForegroundColor Yellow
        Write-Host "  · 想重启汉化：先双击 stop-zh.cmd，再运行本启动器" -ForegroundColor DarkGray
        Write-Host "  · 想看运行状态：同目录下的 injector.log" -ForegroundColor DarkGray
        Start-Sleep -Seconds 5
        exit 0
    }

    $cdpUp = { try { Invoke-RestMethod "http://127.0.0.1:$Port/json/version" -TimeoutSec 2 | Out-Null; $true } catch { $false } }

    if (-not (& $cdpUp)) {
        Write-Host "  正在启动 LearnHarness…" -ForegroundColor DarkGray
        $cmd = '"{0}" --remote-debugging-port={1}' -f $Exe, $Port
        Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd } | Out-Null
        for ($i = 0; $i -lt 150 -and -not (& $cdpUp); $i++) { Start-Sleep -Milliseconds 500 }
        if (-not (& $cdpUp)) {
            Write-Host "  等不到调试端口，注入无法进行。" -ForegroundColor Red
            Write-Host "  若 LearnHarness 已开在别处，请先完整退出（含托盘图标）再试。" -ForegroundColor Yellow
            try { Read-Host "  按回车退出" } catch {}
            exit 1
        }
    }

    $psExe = (Get-Process -Id $PID).Path
    # WMI 创建的控制台程序会被系统分配一个新控制台窗口 → 必须显式隐藏，否则会多弹一个黑窗口
    $child = '"{0}" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{1}" -Background' -f $psExe, $PSCommandPath
    $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $child; CurrentDirectory = $Here }
    if ($r.ReturnValue -ne 0) {
        Write-Host "  后台注入器启动失败（WMI 返回 $($r.ReturnValue)）。" -ForegroundColor Red
        try { Read-Host "  按回车退出" } catch {}
        exit 1
    }

    $ok = $false
    for ($i = 0; $i -lt 80; $i++) {
        Start-Sleep -Milliseconds 700
        try {
            $tail = Get-Content -LiteralPath $LogFile -Tail 6 -Encoding UTF8 -ErrorAction Stop | Out-String
            if ($tail -match "已接入页面") { $ok = $true; break }
        } catch {}
    }

    Write-Host ""
    if ($ok) {
        $n = "?"
        # 直接数词表本身，避免从日志里抓（日志可能残留上一轮的旧数字）
        try {
            $d = [System.IO.File]::ReadAllText($DictFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
            $n = @($d.strings.PSObject.Properties | Where-Object { -not $_.Name.StartsWith("_") }).Count
        } catch {}
        Write-Host "  ✔ 汉化成功，界面已切换为中文（词条 $n 条）。" -ForegroundColor Green
        Write-Host "  本窗口可以关闭了 —— 汉化在后台继续运行。" -ForegroundColor Green
        Write-Host "  · 停止汉化：双击同目录下的 stop-zh.cmd" -ForegroundColor DarkGray
        Write-Host "  · 运行日志：$LogFile" -ForegroundColor DarkGray
        Start-Sleep -Seconds 4
    } else {
        Write-Host "  ✘ 未确认接入成功，请查看日志：$LogFile" -ForegroundColor Red
        Write-Host "  · 若界面仍是英文：先 stop-zh.cmd 再重试；仍不行请把日志发给开发者" -ForegroundColor Yellow
        try { Read-Host "  按回车退出" } catch {}
        exit 1
    }
    exit 0
}

# ── 以下为后台注入器（-Background） ────────────────────────────────────────

try { Set-Content -LiteralPath $LogFile -Value "" -Encoding UTF8 } catch {}

# 单实例：两个注入器同时跑会互相覆盖词表（旧的抢先注入、新的被 __LH_ZH__ 挡住），必须互斥
try {
    $script:Lock = [System.IO.File]::Open($LockFile, [System.IO.FileMode]::OpenOrCreate, [System.IO.FileAccess]::ReadWrite, [System.IO.FileShare]::None)
} catch {
    Write-Log "已有注入器在运行，本次退出。"
    exit 0
}

# ── 词表 → 注入脚本 ─────────────────────────────────────────────────────────
try {
    $dict = [System.IO.File]::ReadAllText($DictFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
} catch {
    Write-Host "  词表 dict.zh.json 解析失败：$($_.Exception.Message)" -ForegroundColor Red
    Write-Host "  常见原因：同一个英文键写了两遍（匹配本身忽略大小写，保留一条即可）。" -ForegroundColor Yellow
    try { Read-Host "  按回车退出" } catch {}
    exit 1
}
$map = [ordered]@{}
foreach ($p in $dict.strings.PSObject.Properties) {
    if ($p.Name.StartsWith("_")) { continue }
    $key = ($p.Name -replace '\s+', ' ').Trim().ToLowerInvariant()
    $map[$key] = $p.Value
}
$stringsJson = ConvertTo-Json -InputObject $map -Compress -Depth 3
$rulesJson   = ConvertTo-Json -InputObject @($dict.rules) -Compress -Depth 4
if ($null -eq $rulesJson -or $rulesJson -eq "") { $rulesJson = "[]" }
$compositesJson = "[]"
if ($null -ne $dict.composites) { $compositesJson = ConvertTo-Json -InputObject @($dict.composites) -Compress -Depth 4 }

# ── AI 兜底配置与缓存（词表没命中时自动翻译，一劳永逸） ────────────────────
$AiConfigFile = Join-Path $Here "ai.zh.json"
$AiCacheFile  = Join-Path $Here "ai-cache.zh.json"
$AiEnabled = $true
$AiModel = "deepseek-chat"
$AiEndpoint = "https://api.deepseek.com/chat/completions"
if (Test-Path $AiConfigFile) {
    try {
        $cfg = [System.IO.File]::ReadAllText($AiConfigFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($null -ne $cfg.enabled) { $AiEnabled = [bool]$cfg.enabled }
        if ($cfg.model) { $AiModel = [string]$cfg.model }
        if ($cfg.endpoint) { $AiEndpoint = [string]$cfg.endpoint }
    } catch {}
}
$AiMap = @{}
if (Test-Path $AiCacheFile) {
    try {
        $c = [System.IO.File]::ReadAllText($AiCacheFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        foreach ($p in $c.PSObject.Properties) { $AiMap[$p.Name] = [string]$p.Value }
    } catch {}
}
$aiSeedJson = "{}"
if ($AiMap.Count -gt 0) {
    $seedParts = @()
    foreach ($kv in $AiMap.GetEnumerator()) {
        $seedParts += ((ConvertTo-Json -InputObject ([string]$kv.Key) -Compress) + ":" + (ConvertTo-Json -InputObject ([string]$kv.Value) -Compress))
    }
    $aiSeedJson = "{" + ($seedParts -join ",") + "}"
}
$script:LhApiKey = [Environment]::GetEnvironmentVariable("DEEPSEEK_API_KEY", "User")
if (-not $script:LhApiKey) { $script:LhApiKey = $env:DEEPSEEK_API_KEY }
if ($AiEnabled -and -not $script:LhApiKey) { $AiEnabled = $false }
$aiEnabledJson = if ($AiEnabled) { "true" } else { "false" }

$template = @'
(() => {
  // 已注入过（同一文档内二次调用）：只补扫，不重复装观察器
  if (window.__LH_ZH__) { try { window.__LH_ZH__.rescan(); } catch (e) {} return; }
  const STRINGS = __STRINGS__;
  const RULES = __RULES__.map(([p, r]) => [new RegExp(p, "i"), r]);
  // 整元素级规则：React 会把 “1.7k tok uncovered” 拆成多个文本节点，逐节点永远对不上
  const COMPOSITES = __COMPOSITES__.map(([p, r]) => [new RegExp(p, "i"), r]);
  // ── AI 兜底：词表/规则都没命中时，把文本排队交给宿主进程翻译（结果进缓存） ──
  const AI_ENABLED = __AI_ENABLED__;
  const AI = Object.create(null);
  (function () { const seed = __AI__ || {}; for (const k in seed) AI[k.toLowerCase()] = seed[k]; })();
  const QUEUE = new Map();   // 小写原文 -> 原文
  // 路径、网址、代码片段、标识符不排队，避免把技术串送出去
  const AI_SKIP = /(?:[\\\/]|:\/\/|@|\{|<|>|=>|_|^\d|^[A-Za-z]:$)/;
  const SKIP = 'script,style,pre,code,kbd,samp,textarea,input,select,option,[contenteditable=""],[contenteditable="true"],[data-lh-zh-skip],[data-testid="user-message"],[data-testid="answered-card"]';
  const norm = (s) => s.replace(/\s+/g, " ").trim();

  function tr(value) {
    const key = value.toLowerCase();
    if (Object.prototype.hasOwnProperty.call(STRINGS, key)) return STRINGS[key];
    // “Dictation language: Chinese (Mandarin, Simplified) (zh-CN)”：前缀与语言名都要译
    const dl = "dictation language: ";
    if (key.startsWith(dl)) {
      const rest = value.slice(dl.length);
      return "语音输入语言：" + (STRINGS[rest.toLowerCase()] || rest);
    }
    // “卡片、输入框、侧边栏 · Empty = #e6e9ef”这类拼接串：前半段查词表，尾段按“留空 = 色值”重排
    const sep = " · Empty = ";
    const at = value.indexOf(sep);
    if (at > 0) {
      const head = STRINGS[value.slice(0, at).toLowerCase()];
      if (head) return head + " · 留空 = " + value.slice(at + sep.length);
    }
    // “Home (Ctrl+6)”这类带快捷键的提示：只译前半段，括号内快捷键保留
    const sc = value.match(/^(.*?) \((?:Ctrl|Alt|Shift|Cmd|⌘|Win)[^)]*\)$/);
    if (sc) {
      const head = STRINGS[sc[1].toLowerCase()];
      if (head) return head + value.slice(sc[1].length);
    }
    // 通用拼接串 “A · B”：两段各自查表，能译就拼回去（时间后缀由后续轮次的正则收尾）
    const parts = value.split(" · ");
    if (parts.length === 2) {
      const a = STRINGS[parts[0].toLowerCase()];
      const b = STRINGS[parts[1].toLowerCase()];
      if (a || b) return (a || parts[0]) + " · " + (b || parts[1]);
    }
    for (const [re, rep] of RULES) if (re.test(value)) return value.replace(re, rep);
    const ai = AI[key];
    if (ai) return ai;
    return null;
  }

  // 排队等待宿主进程翻译：只收“看起来是自然语言”的片段
  function queue(t) {
    if (!AI_ENABLED) return;
    if (t.length < 3 || t.length > 400) return;
    if (/[\u4e00-\u9fff]/.test(t)) return;          // 已含中文的混合串不送
    if (!/[A-Za-z]{2}/.test(t)) return;
    if (!/\s/.test(t) && t.length <= 16) return;   // 单个短词（多为标识符）不送
    if (AI_SKIP.test(t)) return;
    const k = t.toLowerCase();
    if (AI[k] || QUEUE.has(k)) return;
    QUEUE.set(k, t);
  }

  const CONTROL = 'button,[role="button"],[role="tab"],[role="menuitem"],label,summary';
  // 卡片里少数“状态行”属于界面文字而非正文，按前缀放行
  const ALLOW_IN_SKIP = /^(Answered |Your answer|Confidence |New today|Session stats)/i;

  // 叶子元素整体重写：只在元素没有任何子元素时动手，避免破坏结构化内容
  function composite(el) {
    if (!el || el.children.length) return false;
    const t = norm(el.textContent || "");
    if (!t || t.length > 60 || !/[A-Za-z]/.test(t)) return false;
    for (const [re, rep] of COMPOSITES) {
      if (!re.test(t)) continue;
      const out = t.replace(re, rep);
      if (out && out !== t) { el.textContent = out; return true; }
    }
    return false;
  }

  function doText(node) {
    if (!node.isConnected) return;
    const parent = node.parentElement;
    if (!parent) return;
    // 命中保护区的节点跳过——但控件（按钮/标签）与已知状态行例外，散文正文不动
    if (parent.closest(SKIP) && !parent.closest(CONTROL) && !ALLOW_IN_SKIP.test((node.nodeValue || "").trim())) return;
    const raw = node.nodeValue;
    if (!raw || !/[A-Za-z]/.test(raw)) return;
    const lead = raw.match(/^\s*/)[0];
    const tail = raw.match(/\s*$/)[0];
    // 最多 3 轮：先分段译 “A · B”，再由正则收掉时间后缀，避免遗漏前缀
    for (let pass = 0; pass < 3; pass++) {
      const t = norm(node.nodeValue);
      if (!t || t.length > 400) return;
      const out = tr(t);
      if (out == null || out === t) { if (!composite(parent)) queue(t); return; }
      node.nodeValue = lead + out + tail;
    }
  }

  function doAttrs(el) {
    // 只看“祖先”是否在保护区：元素自身的 input/textarea/contenteditable 属性仍要翻
    const anc = el.parentElement;
    if (anc && anc.closest(SKIP) && !el.closest(CONTROL)) return;
    for (const a of ["placeholder", "title", "aria-label", "aria-placeholder", "alt", "data-placeholder"]) {
      const v = el.getAttribute(a);
      if (!v) continue;
      const t = norm(v);
      if (!t || t.length > 400) continue;
      const out = tr(t);
      if (out != null && out !== v) el.setAttribute(a, out);
      else if (out == null) queue(t);
    }
  }

  function scan(root) {
    if (!root) return;
    if (root.nodeType === 3) { doText(root); return; }
    if (root.nodeType !== 1) return;
    // 不因 root 落在保护区就整棵放弃：里面的按钮仍需翻译，
    // 由 doText/doAttrs 自己按“保护区 + 控件例外”逐节点判断。
    doAttrs(root);
    // 先取快照再逐个处理：composite() 会重写叶子元素的内容，
    // 那会让正在遍历的 TreeWalker 失效并提前结束，导致后续节点漏翻。
    const nodes = [];
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    for (let n = walker.nextNode(); n; n = walker.nextNode()) nodes.push(n);
    for (const n of nodes) doText(n);
    if (root.querySelectorAll) for (const el of root.querySelectorAll("[placeholder],[title],[aria-label],[aria-placeholder],[alt],[data-placeholder]")) doAttrs(el);
  }

  // document-start 阶段还没有 <html>/<body>：等到就绪再首扫，别让脚本静默失效
  function start() {
    if (!document.documentElement) { setTimeout(start, 10); return; }
    window.__LH_ZH__ = {
      version: "__VERSION__",
      strings: Object.keys(STRINGS).length,
      rescan: () => scan(document.body),
      // 宿主进程每 1.5s 取一批待翻译文本；译好后 merge 回来并重扫
      takePending: (max) => {
        const out = [];
        for (const [k, v] of QUEUE) { if (out.length >= (max || 20)) break; out.push(v); QUEUE.delete(k); }
        return out;
      },
      merge: (obj) => {
        let n = 0;
        for (const k in obj) {
          const v = obj[k];
          if (typeof v !== "string" || !v) continue;
          AI[k.toLowerCase()] = v; n++;
        }
        if (n) scan(document.body);
        return n;
      },
      aiCount: () => Object.keys(AI).length,
    };
    if (document.body) scan(document.body);
    else document.addEventListener("DOMContentLoaded", () => scan(document.body), { once: true });

    let queued = false;
    const pending = [];
    const attrPending = [];
    new MutationObserver((muts) => {
      for (const m of muts) {
        if (m.type === "childList") { for (const n of m.addedNodes) pending.push(n); }
        else if (m.type === "characterData") pending.push(m.target);
        // 属性也要监听：占位符等是 React 在挂载后才写入的，只监听文本永远等不到
        else if (m.type === "attributes") attrPending.push(m.target);
      }
      if (queued) return;
      if (!pending.length && !attrPending.length) return;
      queued = true;
      // 注意：不能用 requestAnimationFrame——窗口隐藏/最小化时 Chromium 会暂停 rAF，
      // 导致「加载后新出现的文字」永不翻译（实测踩过）。setTimeout 在后台仍会执行。
      setTimeout(() => {
        queued = false;
        for (const n of pending.splice(0)) scan(n);
        for (const el of attrPending.splice(0)) { if (el.isConnected) doAttrs(el); }
      }, 16);
    }).observe(document.documentElement, {
      childList: true,
      subtree: true,
      characterData: true,
      attributes: true,
      attributeFilter: ["placeholder", "title", "aria-label", "aria-placeholder", "alt", "data-placeholder"],
    });
  }
  start();
})();
'@

$version = "$($dict._version)"
if (-not $version) { $version = "1" }
$runtime = $template.Replace("__STRINGS__", $stringsJson).Replace("__RULES__", $rulesJson).Replace("__COMPOSITES__", $compositesJson).Replace("__AI__", $aiSeedJson).Replace("__AI_ENABLED__", $aiEnabledJson).Replace("__VERSION__", $version)

# ── DevTools 协议（只发命令、不订阅事件，因此无需处理事件流） ───────────────
$script:seq = 0

function Connect-Cdp {
    param([string]$WsUrl)
    $ws = New-Object System.Net.WebSockets.ClientWebSocket
    $ws.ConnectAsync([Uri]$WsUrl, [Threading.CancellationToken]::None).Wait(8000) | Out-Null
    if ($ws.State -ne [System.Net.WebSockets.WebSocketState]::Open) { throw "WebSocket 未打开" }
    return $ws
}

function Send-Cdp {
    param($Ws, [string]$Method, $Params = @{})
    $script:seq++
    $id = $script:seq
    $payload = @{ id = $id; method = $Method; params = $Params } | ConvertTo-Json -Compress -Depth 8
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    $seg = New-Object System.ArraySegment[byte] -ArgumentList @(,$bytes)
    $Ws.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait(8000) | Out-Null

    $buf = New-Object byte[] 1048576
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 200; $i++) {
        $segR = New-Object System.ArraySegment[byte] -ArgumentList @(,$buf)
        $task = $Ws.ReceiveAsync($segR, [Threading.CancellationToken]::None)
        if (-not $task.Wait(8000)) { throw "等响应超时：$Method" }
        $res = $task.Result
        [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($buf, 0, $res.Count))
        if ($res.EndOfMessage) {
            $text = $sb.ToString()
            [void]$sb.Clear()
            $obj = $text | ConvertFrom-Json
            if ($obj.id -eq $id) { return $obj }
        }
    }
    throw "响应帧异常：$Method"
}

function Test-Cdp {
    try { Invoke-RestMethod "http://127.0.0.1:$Port/json/version" -TimeoutSec 2 | Out-Null; return $true } catch { return $false }
}

function Get-PageTargets {
    $all = Invoke-RestMethod "http://127.0.0.1:$Port/json/list" -TimeoutSec 3
    # 插件视图跑在 about:srcdoc 的独立 iframe target（OOPIF）里，必须一并接入
    return @($all | Where-Object {
        ($_.type -eq "page" -and $_.url -match '^https?://127\.0\.0\.1:') -or
        ($_.type -eq "iframe" -and $_.url -match '^(about:srcdoc|about:blank|https?://127\.0\.0\.1:)')
    })
}

# ── AI 兜底：把页面排队来的英文批量翻译（DeepSeek，键取自用户环境变量） ──────
function Get-LhApiKey {
    return $script:LhApiKey
}

function Invoke-LhTranslate {
    param([string[]]$Texts)
    if (-not $Texts -or $Texts.Count -eq 0) { return $null }
    $key = Get-LhApiKey
    if (-not $key) { return $null }
    # 用“按顺序返回数组”而不是“按原文做键”：后者模型偶尔会改动标点/大小写，导致整批对不上
    $sys = '你是软件界面与学习笔记的翻译器。用户给出一个 JSON 字符串数组，请把每一项翻成简体中文，按原顺序返回等长数组；保留代码标识、缩写与专有名词（如 O(n)、API、HTTP、JSON）；不要解释、不要合并。只输出 {"t":["译文1","译文2",...]}。'
    $payload = @{
        model = $AiModel
        messages = @(
            @{ role = "system"; content = $sys },
            @{ role = "user"; content = (ConvertTo-Json -InputObject @($Texts) -Compress) }
        )
        response_format = @{ type = "json_object" }
        temperature = 0
        max_tokens = 3000
    } | ConvertTo-Json -Depth 8 -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
    $resp = Invoke-WebRequest -Uri $AiEndpoint -Method Post -Headers @{ Authorization = "Bearer $key" } -ContentType "application/json; charset=utf-8" -Body $bytes -TimeoutSec 45 -UseBasicParsing
    $raw = [System.Text.Encoding]::UTF8.GetString($resp.RawContentStream.ToArray())
    $obj = $raw | ConvertFrom-Json
    $content = $obj.choices[0].message.content
    if (-not $content) { return $null }
    try { $parsed = $content | ConvertFrom-Json } catch { return $null }
    if (-not $parsed.t) { return $null }
    return @($parsed.t)
}

# ── 启动应用（WMI 创建 → 不继承本控制台/job，关窗口不会带走应用） ────────────
if (-not (Test-Cdp)) {
    Write-Log "正在启动 LearnHarness…"
    $cmd = '"{0}" --remote-debugging-port={1}' -f $Exe, $Port
    $r = Invoke-CimMethod -ClassName Win32_Process -MethodName Create -Arguments @{ CommandLine = $cmd }
    if ($r.ReturnValue -ne 0) {
        Write-Log "启动失败（WMI 返回 $($r.ReturnValue)），改用普通启动…"
        Start-Process -FilePath $Exe -ArgumentList "--remote-debugging-port=$Port" | Out-Null
    }
    $ok = $false
    for ($i = 0; $i -lt 120; $i++) {
        if (Test-Cdp) { $ok = $true; break }
        if ($i -eq 20) { Write-Log "仍在等待调试端口…（若 LearnHarness 已开着，请先完整退出它——含托盘图标——再重试）" }
        Start-Sleep -Milliseconds 500
    }
    if (-not $ok) {
        Write-Log "调试端口 60 秒内未就绪，注入无法进行。"
        try { Read-Host "  按回车退出" } catch {}
        exit 1
    }
}

Write-Log ("汉化已启用，词表 {0} 条。后台运行中；停止请运行 stop-zh.cmd。" -f $map.Count)
if ($AiEnabled) {
    Write-Log ("AI 兜底已启用（{0}，已有译文 {1} 条）：词表没命中的界面文字与长句会自动翻译并缓存。" -f $AiModel, $AiMap.Count)
} else {
    Write-Log "AI 兜底未启用（ai.zh.json 关闭或缺少 DEEPSEEK_API_KEY），仅使用词表。"
}

# ── 常驻：接入每个页面目标，页面刷新/重开自动重注入 ────────────────────────
$sessions = @{}   # targetId -> @{ Ws = ...; Url = ... }
$misses = 0
$script:lastAi = (Get-Date).AddSeconds(-10)

while ($true) {
    try {
        $targets = Get-PageTargets
        $misses = 0
        foreach ($t in $targets) {
            $existing = $sessions[$t.id]
            if ($existing -and $existing.Ws.State -eq [System.Net.WebSockets.WebSocketState]::Open) { continue }

            try {
                $ws = Connect-Cdp -WsUrl $t.webSocketDebuggerUrl

                # 本机 Chromium 152 实测：不先 Page.enable，addScriptToEvaluateOnNewDocument
                # 会返回 identifier 但刷新后并不执行（静默失效）。
                $pe = Send-Cdp -Ws $ws -Method "Page.enable"
                if ($pe.error) { Write-Log ("Page.enable 失败：" + (ConvertTo-Json $pe.error -Compress -Depth 5)) }

                $reg = Send-Cdp -Ws $ws -Method "Page.addScriptToEvaluateOnNewDocument" -Params @{ source = $runtime }
                if ($reg.error) { Write-Log ("注册新文档脚本被拒：" + (ConvertTo-Json $reg.error -Compress -Depth 5)) }

                $ev = Send-Cdp -Ws $ws -Method "Runtime.evaluate" -Params @{ expression = $runtime; returnByValue = $true }
                if ($ev.error) {
                    Write-Log ("注入命令被拒：" + (ConvertTo-Json $ev.error -Compress -Depth 5))
                } elseif ($ev.result.exceptionDetails) {
                    $desc = $ev.result.exceptionDetails.exception.description
                    if (-not $desc) { $desc = $ev.result.exceptionDetails.text }
                    Write-Log ("注入脚本报错：" + $desc)
                }

                $chk = Send-Cdp -Ws $ws -Method "Runtime.evaluate" -Params @{ expression = "window.__LH_ZH__ ? window.__LH_ZH__.strings : 0"; returnByValue = $true }
                $n = $chk.result.result.value
                $sessions[$t.id] = @{ Ws = $ws; Url = $t.url }
                Write-Log "已接入页面 $($t.url)（页面自检词条：$n）"
            } catch {
                Write-Log "接入页面失败：$($_.Exception.Message)"
            }
        }
    } catch {
        $misses++
        if ($misses -eq 5) { Write-Log "调试端口暂时无响应，继续重试…" }
        if ($misses -gt 240) { Write-Log "连续 6 分钟无法连接，退出。"; break }
    }
    # ── AI 兜底：每 1.5s 向各页面取一批待翻译文本，译好后回填并缓存 ──────
    if ($AiEnabled -and $sessions.Count -gt 0 -and ((Get-Date) - $script:lastAi).TotalSeconds -ge 1.5) {
        $script:lastAi = Get-Date
        foreach ($tid in @($sessions.Keys)) {
            $s = $sessions[$tid]
            if (-not $s -or $s.Ws.State -ne [System.Net.WebSockets.WebSocketState]::Open) { continue }
            try {
                $take = Send-Cdp -Ws $s.Ws -Method "Runtime.evaluate" -Params @{
                    expression = "JSON.stringify((window.__LH_ZH__ && window.__LH_ZH__.takePending) ? window.__LH_ZH__.takePending(24) : [])"
                    returnByValue = $true
                }
                $rawv = $take.result.result.value
                if (-not $rawv -or $rawv -eq "[]") { continue }
                $items = @($rawv | ConvertFrom-Json)
                if ($items.Count -eq 0) { continue }
                # 同一串 5 分钟内不重复送翻译（避免页面反复重渲染导致的重复计费）
                $now = Get-Date
                if (-not $script:Sent) { $script:Sent = @{} }
                $items = @($items | Where-Object { -not $script:Sent.ContainsKey($_) -or ($now - $script:Sent[$_]).TotalSeconds -gt 300 })
                if ($items.Count -eq 0) { continue }

                # 注意 @()：PS 会把“单元素数组”拆成字符串，导致后面按索引取到单个字符
                $trans = @(Invoke-LhTranslate -Texts $items)
                if ($trans.Count -eq 0) { continue }

                $pairs = @{}
                for ($i = 0; $i -lt $items.Count -and $i -lt $trans.Count; $i++) {
                    $src = [string]$items[$i]
                    $dst = [string]$trans[$i]
                    $script:Sent[$src] = $now
                    if (-not $src -or -not $dst) { continue }
                    if ($dst -eq $src) { continue }   # 模型原样返回的不进缓存
                    $pairs[$src] = $dst
                    $AiMap[$src] = $dst
                }
                if ($pairs.Count -eq 0) { continue }

                # 手工拼 JSON：PS 5.1 的 ConvertTo-Json 对 Hashtable 键类型敏感，会直接抛错
                $kvParts = @()
                foreach ($kv in $pairs.GetEnumerator()) {
                    $kJson = ConvertTo-Json -InputObject ([string]$kv.Key) -Compress
                    $vJson = ConvertTo-Json -InputObject ([string]$kv.Value) -Compress
                    $kvParts += ($kJson + ":" + $vJson)
                }
                $mergeJson = "{" + ($kvParts -join ",") + "}"
                Send-Cdp -Ws $s.Ws -Method "Runtime.evaluate" -Params @{
                    expression = "window.__LH_ZH__ && window.__LH_ZH__.merge($mergeJson)"
                    returnByValue = $true
                } | Out-Null
                $firstKey = [string]($pairs.Keys | Select-Object -First 1)
                $keyInfo = "长度$($firstKey.Length) 尾:" + $(if ($firstKey.Length -gt 24) { $firstKey.Substring($firstKey.Length - 24) } else { $firstKey })
                Write-Log ("AI 兜底：本次译出 {0} 条（缓存共 {1} 条）{2}" -f $pairs.Count, $AiMap.Count, $keyInfo)
                try {
                    $cacheParts = @()
                    foreach ($kv in $AiMap.GetEnumerator()) {
                        $cacheParts += ((ConvertTo-Json -InputObject ([string]$kv.Key) -Compress) + ":" + (ConvertTo-Json -InputObject ([string]$kv.Value) -Compress))
                    }
                    [System.IO.File]::WriteAllText($AiCacheFile, "{" + ($cacheParts -join ",") + "}", (New-Object System.Text.UTF8Encoding($false)))
                } catch { Write-Log ("写缓存失败：" + $_.Exception.Message) }
            } catch {
                $msg = $_.Exception.Message
                if ($msg.Length -gt 120) { $msg = $msg.Substring(0, 120) + "…" }
                Write-Log ("AI 兜底失败(行 $($_.InvocationInfo.ScriptLineNumber))：" + $msg)
            }
        }
    }

    Start-Sleep -Milliseconds 1500
}

Write-Host ""
Write-Host "  注入器已退出。应用若仍在运行，按 Ctrl+R 刷新窗口即恢复英文界面。" -ForegroundColor DarkGray
try { Read-Host "  按回车关闭" } catch {}
