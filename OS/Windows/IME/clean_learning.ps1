# 微軟注音: 不用重新開機，關掉所有正在用注音輸入法的程式，清掉學習紀錄裡的舊詞(自動學習不關)。
# 輸入法在程式裡執行時，會把記憶體裡的舊詞寫回學習紀錄，所以要先全部關掉再改。不要用系統管理員執行。
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'learning.ps1')

# 本身和上層程式(例如 Windows Terminal)不能關，否則腳本自己會被關掉
function Get-ProtectedIds {
    $ids = @{}
    $id = $PID
    while ($id -and -not $ids.ContainsKey($id)) {
        $ids[$id] = $true
        $parent = Get-CimInstance Win32_Process -Filter "ProcessId = $id" -ErrorAction SilentlyContinue
        $id = if ($parent) { $parent.ParentProcessId } else { 0 }
    }
    $ids
}

# 目前使用者、載入了注音輸入法(C:\Windows\...\IME\IMETC\)的程式
function Get-ImeProcesses {
    $protected = Get-ProtectedIds
    $session = (Get-Process -Id $PID).SessionId
    foreach ($p in Get-Process -ErrorAction SilentlyContinue) {
        if ($protected.ContainsKey($p.Id) -or $p.SessionId -ne $session) { continue }
        try { if ($p.Modules | Where-Object { $_.FileName -like '*\IME\IMETC\*' }) { $p } } catch { }
    }
}

function Stop-All($list) {
    $list | Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
}

$procs = @(Get-ImeProcesses)
if ($procs) {
    '這些程式正在使用注音輸入法，會被強制關閉(沒存檔的內容會不見):'
    '  ' + (($procs | Group-Object ProcessName | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ', ')
    if ((Read-Host '先存檔，然後輸入 Y 繼續') -ne 'y') { '沒有改。'; return }
    Stop-All $procs
}
Clear-Learning
if (Test-Learning) { '[NG] 學習紀錄還有舊詞。請改用 apply.bat (開機時清)。' } else { '[OK] 學習紀錄已清乾淨。現在可以重新打開 Edge 等程式。' }
'輸入法會自動重新啟動；若打字沒反應，登出再登入。'
