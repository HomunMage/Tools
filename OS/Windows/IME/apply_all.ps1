# 微軟注音: 一次換掉 manifest.json 列出的詞庫(套用前的檔留成 *.IMD.bak_all)。重新啟動時換檔，並清掉學習紀錄裡 rules.json 列的舊詞。
# 用法: 雙擊 apply.bat 套用，雙擊 restore.bat 還原。重開機後權限會自動設回去。
param([switch]$Restore, [switch]$Finish)   # -Finish: 開機工作用，只收尾
$ErrorActionPreference = 'Stop'
$dir     = 'C:\Windows\IME\IMETC\DICTS'
# 放在只有管理員能寫的位置: 開機工作用 SYSTEM 執行裡面的腳本
$work    = "$env:SystemRoot\IMEPatch"
$state   = "$work\all_acl.json"   # 原權限暫存
$task    = 'IMEPatchFinish'
# 學習紀錄的清理另外放，clean_learning.bat 也用
. (Join-Path $PSScriptRoot 'learning.ps1')
$targets = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'manifest.json') -Raw | ConvertFrom-Json
function Sha($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
function Run($exe, [string[]]$a) { & $exe @a | Out-Null; if ($LASTEXITCODE -ne 0) { throw "$exe $a 失敗 ($LASTEXITCODE)" } }
function Grant($p) { Run takeown @('/f', $p, '/a'); Run icacls @($p, '/grant', '*S-1-5-32-544:(F)', '*S-1-5-18:(F)') }

function Assert-Ready {
    $me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw '請用「以系統管理員身分執行」的 PowerShell。' }
    # 其他腳本還沒收尾時，資料夾權限不是原狀，不能再記一次
    $other = Get-ChildItem -LiteralPath $PSScriptRoot -Filter '*_acl.json' | Where-Object Name -ne 'all_acl.json'
    if ($other) { throw "請先完成另一個修改(重開機後再執行一次): $($other.Name)" }
}

function Restore-Perm {
    if (-not (Test-Path -LiteralPath $state)) { return }
    $p = Get-Content -LiteralPath $state -Raw | ConvertFrom-Json
    $items = @()
    foreach ($t in $targets) {
        $file = "$dir\$($t.name).IMD"
        $sddl = $p.files.($t.name)
        $paths = @($file, "$file.bak_all", "$file.new")
        $paths += @(Get-ChildItem -LiteralPath $dir -Filter "$($t.name).IMD.old_all_*" | ForEach-Object FullName)
        foreach ($path in $paths) { $items += , @($path, $sddl) }
    }
    $items += , @($dir, $p.dir)
    $ok = $true
    foreach ($item in $items) {
        if (-not $item[1] -or -not (Test-Path -LiteralPath $item[0])) { continue }
        try {
            Run takeown @('/f', $item[0], '/a')
            Run icacls @($item[0], '/grant', '*S-1-5-32-544:(F)')
            Run icacls @($item[0], '/setowner', 'NT SERVICE\TrustedInstaller')
            $acl = Get-Acl -LiteralPath $item[0]
            $acl.SetSecurityDescriptorSddlForm($item[1], 'Access')
            Set-Acl -LiteralPath $item[0] -AclObject $acl
        } catch { $ok = $false; Write-Warning "權限還原失敗: $($item[0]) $_" }
    }
    if ($ok) { Remove-Item -LiteralPath $state; '權限已設回原狀。' }
}

# 萬一開機時只換到一半(原檔改名了、新檔沒貼上)，把套用前的版本放回去
function Repair-Missing {
    $broken = $false
    foreach ($t in $targets) {
        $file = "$dir\$($t.name).IMD"
        if (Test-Path -LiteralPath $file) { continue }
        if ((Sha "$file.bak_all") -ne $t.old) { throw "找不到 $file，備份也不對。請執行 sfc /scannow" }
        Grant $dir
        Copy-Item -LiteralPath "$file.bak_all" $file
        $broken = $true
    }
    if ($broken) { Restore-Perm; throw '換檔沒有完成，缺少的檔案已放回去。' }
}

# 回傳還需要換的檔案；任何一個版本不對就整個停下
function Get-Todo {
    foreach ($t in $targets) {
        $file = "$dir\$($t.name).IMD"
        if ($Restore) { $src = "$file.bak_all"; $want = $t.old; $from = $t.new }
        else          { $src = Join-Path $PSScriptRoot "$($t.name).IMD"; $want = $t.new; $from = $t.old }
        $cur = Sha $file
        if ($cur -eq $want) { continue }
        if ($cur -ne $from -and $t.previous -notcontains $cur) { throw "$($t.name).IMD 跟預期的版本不同，全部不改。hash=$cur" }
        @{ name = $t.name; file = $file; src = $src; want = $want; old = $t.old }
    }
}

function Test-Scheduled($todo) {
    $pending = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager').PendingFileRenameOperations
    foreach ($x in $todo) { if ($pending -like "*$($x.file).new*") { return $true } }
    return $false
}

function Assert-Sources($todo) {
    foreach ($x in $todo) {
        if ((Sha $x.src) -ne $x.want) { throw "來源檔 hash 不符: $($x.src)" }
        $bak = "$($x.file).bak_all"
        if (-not $Restore -and (Test-Path -LiteralPath $bak) -and (Sha $bak) -ne $x.old) { throw "已有內容不同的 $bak，請先自行改名保存" }
    }
}

function Save-Perm {
    if (Test-Path -LiteralPath $state) { return }
    $files = @{}
    foreach ($t in $targets) { $files[$t.name] = (Get-Acl -LiteralPath "$dir\$($t.name).IMD").GetSecurityDescriptorSddlForm('Access') }
    @{ dir = (Get-Acl -LiteralPath $dir).GetSecurityDescriptorSddlForm('Access'); files = $files } |
        ConvertTo-Json | Set-Content -LiteralPath $state
}

# 開機時換檔是 SYSTEM 帳號做的，要暫時給它完整權限
function Copy-Staged($x) {
    $staged = "$($x.file).new"
    Grant $x.file
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged -Force }
    Copy-Item -LiteralPath $x.src $staged
    Run icacls @($staged, '/grant', '*S-1-5-32-544:(F)', '*S-1-5-18:(F)')
    if ((Sha $staged) -ne $x.want) { throw "暫存檔驗證失敗: $staged" }
}

# 4 = 延到重新開機時執行; 順序: 原檔改名 -> 新檔就位
function Register-Swap($x) {
    $old = "$($x.file).bak_all"
    if (Test-Path -LiteralPath $old) { $old = "$($x.file).old_all_" + (Get-Date -Format yyyyMMddHHmmss) }
    foreach ($move in @(@($x.file, $old), @("$($x.file).new", $x.file))) {
        if (-not [Win32.Native]::MoveFileEx($move[0], $move[1], 4)) {
            throw "排程失敗, 錯誤碼 $([Runtime.InteropServices.Marshal]::GetLastWin32Error())。若之後重開機，開機後請立刻再執行一次本腳本。"
        }
    }
}

function Register-Finish {
    New-Item -ItemType Directory -Force $work | Out-Null
    foreach ($name in 'apply_all.ps1', 'manifest.json', 'rules.json', 'learning.ps1') { Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) "$work\$name" -Force }
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$work\apply_all.ps1`" -Finish"
    Register-ScheduledTask -TaskName $task -Action $action -Trigger (New-ScheduledTaskTrigger -AtStartup) -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
}

function Remove-Finish {
    if (Test-Path -LiteralPath $state) { return }   # 權限還沒設回去，下次開機再試
    Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue
}

# 舊版腳本把原權限記在自己旁邊，搬過來沿用
function Import-OldState {
    $old = Join-Path $PSScriptRoot 'all_acl.json'
    if ($PSScriptRoot -eq $work -or -not (Test-Path -LiteralPath $old)) { return }
    New-Item -ItemType Directory -Force $work | Out-Null
    if (Test-Path -LiteralPath $state) { Remove-Item -LiteralPath $old } else { Move-Item -LiteralPath $old $state }
}

function Request-Restart {
    if ((Read-Host '現在重新啟動嗎? (Y/N)') -eq 'y') { Restart-Computer } else { '請稍後從「開始 > 電源 > 重新啟動」(不是關機)。' }
}

function Main {
    if ($Finish) {
        try { Clear-Learning; Repair-Missing; Restore-Perm } finally { Remove-Finish }
        return
    }
    Assert-Ready
    Import-OldState
    Repair-Missing
    $todo = @(Get-Todo)
    if ($todo.Count -eq 0) {
        Restore-Perm
        if (-not $Restore) {   # 詞庫已是新的。輸入法關閉時會把記憶體裡的舊詞寫回學習紀錄，所以開機時再清一次
            Register-Finish
            '重新啟動時再清一次學習紀錄裡的舊詞。'
            Request-Restart
            return
        }
        Remove-Finish
        if ($Restore) { '完成: 已回到套用前的詞庫。' } else { '完成: 目前是新詞庫。請打字測試。' }
        return
    }
    if (Test-Scheduled $todo) { '已經排程好了。'; Request-Restart; return }
    Assert-Sources $todo
    New-Item -ItemType Directory -Force $work | Out-Null
    Save-Perm
    Add-Type -Namespace Win32 -Name Native -MemberDefinition '[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool MoveFileEx(string from, string to, int flags);'
    try {
        Register-Finish
        Grant $dir
        foreach ($x in $todo) { Copy-Staged $x }     # 全部準備好才排程
        foreach ($x in $todo) { Register-Swap $x }
    } catch {
        Restore-Perm
        Remove-Finish
        throw
    }
    '排程好了。'
    Request-Restart
}

Main
