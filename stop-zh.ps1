# 停止汉化：结束正在运行的注入器进程（LearnHarness 本身不受影响）
# 对应场景：启动器提示“已有一个汉化实例在运行”，但你找不到那个窗口。

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host ""
Write-Host "  LearnHarness 汉化 · 停止" -ForegroundColor Cyan
Write-Host "  -----------------------" -ForegroundColor DarkGray

$procs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" |
    Where-Object { $_.CommandLine -like "*start-zh.ps1*" -and $_.ProcessId -ne $PID })

if ($procs.Count -eq 0) {
    Write-Host "  当前没有正在运行的汉化实例。" -ForegroundColor Yellow
} else {
    foreach ($p in $procs) {
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop; Write-Host "  已停止：PID $($p.ProcessId)" }
        catch { Write-Host "  停止失败：PID $($p.ProcessId) — $($_.Exception.Message)" -ForegroundColor Red }
    }
}

$lock = Join-Path $PSScriptRoot "injector.lock"
if (Test-Path $lock) {
    try { Remove-Item -LiteralPath $lock -Force -ErrorAction Stop; Write-Host "  锁文件已清理。" }
    catch { Write-Host "  锁文件暂时被占用（进程正在退出），稍后会自动释放。" -ForegroundColor DarkGray }
}

Write-Host ""
Write-Host "  提示：LearnHarness 若仍开着，按 Ctrl+R 刷新窗口即恢复英文界面。" -ForegroundColor DarkGray
Start-Sleep -Seconds 2
