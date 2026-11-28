# 微軟注音: 把 ㄋㄚˇㄒㄧㄝ 的「那些」改成「哪些」(原檔留成 IMTCL.IMD.bak，貼上新的 IMTCL.IMD)
# 檔案使用中換不掉，所以排程在「重新啟動」時換。重開機後再執行一次(同樣的指令)把權限設回去。
# 用法(系統管理員 PowerShell): .\patch_naxie.ps1            套用
#                              .\patch_naxie.ps1 -Restore   還原
param([switch]$Restore)
$ErrorActionPreference = 'Stop'
$dir  = 'C:\Windows\IME\IMETC\DICTS'
$file = "$dir\IMTCL.IMD"
$bak  = "$file.bak"
$new  = Join-Path $PSScriptRoot 'IMTCL.IMD'   # 新檔放在腳本旁邊
$shaOld = '22DCDC3B4576E50CC825ACC03E5C956904842F9E6FE75526F2032925E25E1AF0'
$shaNew = 'AA753DC59D7B83FF01CB1F4FC8BE40D215F7BA69FB1662E72B0F830C34E0742D'
function Sha($p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
function Run($exe, [string[]]$a) { & $exe @a | Out-Null; if ($LASTEXITCODE -ne 0) { throw "$exe $a 失敗 ($LASTEXITCODE)" } }

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw '請用「以系統管理員身分執行」的 PowerShell。' }

$state  = Join-Path $PSScriptRoot 'naxie_acl.json'   # 原權限暫存
$staged = "$file.new"

function Restore-Perm {
    if (-not (Test-Path -LiteralPath $state)) { return }
    $p = Get-Content -LiteralPath $state -Raw | ConvertFrom-Json
    $items = @(@($file, $p.file), @($bak, $p.file), @($staged, $p.file))
    $items += @(Get-ChildItem -LiteralPath $dir -Filter 'IMTCL.IMD.old_*' | ForEach-Object { , @($_.FullName, $p.file) })
    $items += , @($dir, $p.dir)
    $ok = $true
    foreach ($item in $items) {
        if (-not (Test-Path -LiteralPath $item[0])) { continue }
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

# 萬一開機時只換到一半(原檔改名了、新檔沒貼上)，把原版放回去
if (-not (Test-Path -LiteralPath $file)) {
    if ((Sha $bak) -ne $shaOld) { throw "找不到 $file，備份也不對。請執行 sfc /scannow" }
    Run takeown @('/f', $dir, '/a')
    Run icacls @($dir, '/grant', '*S-1-5-32-544:(F)')
    Copy-Item -LiteralPath $bak $file
    Restore-Perm
    throw '換檔沒有完成，已把原版放回去。請把這段訊息貼給我。'
}

$cur = Sha $file
if ($Restore) { $src = $bak; $want = $shaOld; $from = $shaNew }
else          { $src = $new; $want = $shaNew; $from = $shaOld }

if ($cur -eq $want) {
    Restore-Perm
    if ($Restore) { '完成: 目前是原版詞庫。' } else { '完成: 目前是新詞庫。請打 ㄋㄚˇㄒㄧㄝ 測試。' }
    return
}
if ($cur -ne $from) { throw "IMTCL.IMD 跟預期的版本不同(可能被 Windows Update 換過)，不改。hash=$cur" }

$pending = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager').PendingFileRenameOperations
if ($pending -like "*$staged*") { '已經排程好了，請按「重新啟動」。'; return }

if ((Sha $src) -ne $want) { throw "來源檔 hash 不符: $src" }
if (-not $Restore -and (Test-Path -LiteralPath $bak) -and (Sha $bak) -ne $shaOld) { throw "已有內容不同的 $bak，請先自行改名保存" }
if (-not (Test-Path -LiteralPath $state)) {
    @{ dir  = (Get-Acl -LiteralPath $dir).GetSecurityDescriptorSddlForm('Access')
       file = (Get-Acl -LiteralPath $file).GetSecurityDescriptorSddlForm('Access') } |
        ConvertTo-Json | Set-Content -LiteralPath $state
}
if (Test-Path -LiteralPath $bak) { $old = "$file.old_" + (Get-Date -Format yyyyMMddHHmmss) } else { $old = $bak }

Add-Type -Namespace Win32 -Name Native -MemberDefinition '[DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)] public static extern bool MoveFileEx(string from, string to, int flags);'
try {
    # 開機時換檔是 SYSTEM 帳號做的，要暫時給它完整權限
    foreach ($t in @($dir, $file)) {
        Run takeown @('/f', $t, '/a')
        Run icacls @($t, '/grant', '*S-1-5-32-544:(F)', '*S-1-5-18:(F)')
    }
    if (Test-Path -LiteralPath $staged) { Remove-Item -LiteralPath $staged -Force }
    Copy-Item -LiteralPath $src $staged
    Run icacls @($staged, '/grant', '*S-1-5-32-544:(F)', '*S-1-5-18:(F)')
    if ((Sha $staged) -ne $want) { throw '暫存檔驗證失敗' }
    # 4 = 延到重新開機時執行; 順序: 原檔改名 -> 新檔就位
    foreach ($move in @(@($file, $old), @($staged, $file))) {
        if (-not [Win32.Native]::MoveFileEx($move[0], $move[1], 4)) {
            throw "排程失敗, 錯誤碼 $([Runtime.InteropServices.Marshal]::GetLastWin32Error())"
        }
    }
} catch {
    Restore-Perm
    throw
}
'排程好了。請按「開始 > 電源 > 重新啟動」(不是關機)。開機後再執行一次同一個指令。'
