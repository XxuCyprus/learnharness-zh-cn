# 停止汉化：结束后台注入器，并刷新窗口让界面**立刻**恢复英文
# （只停止注入并不会自动回滚已翻译的界面，必须刷新页面才回英文——这里替你做了）

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Port = 9333
$Here = $PSScriptRoot

Write-Host ""
Write-Host "  LearnHarness 汉化 · 停止" -ForegroundColor Cyan
Write-Host "  -----------------------" -ForegroundColor DarkGray

$procs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like "*start-zh.ps1*" -and $_.ProcessId -ne $PID })

if ($procs.Count -eq 0) {
    Write-Host "  当前没有正在运行的汉化实例。" -ForegroundColor Yellow
} else {
    foreach ($p in $procs) {
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop; Write-Host "  已停止注入器：PID $($p.ProcessId)" }
        catch { Write-Host "  停止失败：PID $($p.ProcessId) — $($_.Exception.Message)" -ForegroundColor Red }
    }
}

$lock = Join-Path $Here "injector.lock"
if (Test-Path $lock) {
    try { Remove-Item -LiteralPath $lock -Force -ErrorAction Stop } catch {}
}

# ── 刷新窗口，让已翻译的 DOM 回滚成英文 ────────────────────────────────────
function Test-Cdp {
    try { Invoke-RestMethod "http://127.0.0.1:$Port/json/version" -TimeoutSec 1 | Out-Null; return $true } catch { return $false }
}

if (Test-Cdp) {
    $reloaded = 0
    try {
        $targets = Invoke-RestMethod "http://127.0.0.1:$Port/json/list" -TimeoutSec 2
        foreach ($t in @($targets | Where-Object { $_.type -eq "page" })) {
            try {
                $ws = New-Object System.Net.WebSockets.ClientWebSocket
                $ws.ConnectAsync([Uri]$t.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait(5000) | Out-Null
                $payload = '{"id":1,"method":"Page.reload","params":{"ignoreCache":true}}'
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($payload)
                $seg = New-Object System.ArraySegment[byte] -ArgumentList @(, $bytes)
                $ws.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [Threading.CancellationToken]::None).Wait(5000) | Out-Null
                $ws.Dispose()
                $reloaded++
            } catch {
                Write-Host "  刷新失败（请手动按 Ctrl+R）：$($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    } catch {}
    if ($reloaded -gt 0) { Write-Host "  已刷新窗口：界面恢复英文。" -ForegroundColor Green }
} else {
    Write-Host "  应用未在运行（或未开调试端口），无需刷新。" -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "  提示：LearnHarness 仍然开着，只是回到英文界面。" -ForegroundColor DarkGray
Start-Sleep -Seconds 3
