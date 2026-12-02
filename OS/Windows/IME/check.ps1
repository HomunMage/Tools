# 只讀取、不修改。逐詞列出: 詞庫還剩什麼、學習紀錄還有幾筆。畫面顯示，並存成 check.txt
$ErrorActionPreference = 'Stop'
$dir  = 'C:\Windows\IME\IMETC\DICTS'
$user = "$env:APPDATA\Microsoft\IME\15.0\IMETC"

function Read-Shared($path) {   # 檔案使用中也能讀
    $s = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try { $m = New-Object IO.MemoryStream; $s.CopyTo($m); , $m.ToArray() } finally { $s.Dispose() }
}
# build.py 填入，腳本不必帶 json 檔
$embedded = @{ manifest = '@MANIFEST@'; rules = '@RULES@' }
# 先存進變數再輸出: PowerShell 5.1 才會把 JSON 清單逐項送出
function Read-Json($name) {
    $json = $embedded[$name] | ConvertFrom-Json
    $json
}

# 把 IMTCL.IMD 解回文字
function Read-Lexicon {
    $ph  = Read-Shared "$dir\IMTCPH.IMD"
    $lex = Read-Shared "$dir\IMTCL.IMD"
    $n = [BitConverter]::ToUInt32($lex, 0x28)
    $starts = 0..$n | ForEach-Object { [int][BitConverter]::ToUInt32($lex, 0x80 + 4 * $_) }
    $data = 0x80 + 8 * ($n + 1)
    $sb = New-Object Text.StringBuilder
    for ($i = 0; $i -lt $starts[$n]; $i++) {
        $k = [BitConverter]::ToUInt16($lex, $data + 2 * $i) - 0x1900
        $c = if ($k -ge 0 -and $k -lt 38202) { [char][BitConverter]::ToUInt16($ph, 0x9AEF0 + 2 * $k) } else { [char]'?' }
        [void]$sb.Append($c)
    }
    @{ text = $sb.ToString(); starts = $starts; n = $n }
}

# 詞庫裡含有 $key 的詞
function Find-Words($lex, $key) {
    $p = $lex.text.IndexOf($key, [StringComparison]::Ordinal)
    while ($p -ge 0) {
        for ($len = 1; $len -le $lex.n; $len++) { if ($p -lt $lex.starts[$len]) { break } }
        $begin = $p - (($p - $lex.starts[$len - 1]) % $len)
        if ($p + $key.Length -le $begin + $len) { $lex.text.Substring($begin, $len) }
        $p = $lex.text.IndexOf($key, $p + 1, [StringComparison]::Ordinal)
    }
}

function Count-Text($text, $key) { ($text.Length - $text.Replace($key, '').Length) / $key.Length }

function Get-FileStatus {
    foreach ($t in Read-Json 'manifest') {
        $hash = (Get-FileHash -LiteralPath "$dir\$($t.name).IMD" -Algorithm SHA256).Hash
        if ($hash -eq $t.new) { "[OK] $($t.name).IMD 是新詞庫" } else { "[NG] $($t.name).IMD 不是這個資料夾的新詞庫  hash=$hash" }
    }
}

# 學習紀錄為什麼沒清掉: 看檔案時間、開機清理的工作、Edge 開了多久
function Get-Diagnosis {
    '== 診斷'
    "上次開機: $((Get-CimInstance Win32_OperatingSystem).LastBootUpTime)"
    foreach ($f in Get-ChildItem -LiteralPath $user -File | Sort-Object LastWriteTime) { "$($f.LastWriteTime)  $($f.Length)  $($f.Name)" }
    $task = Get-ScheduledTask -TaskName 'IMEPatchFinish' -ErrorAction SilentlyContinue
    if ($task) { "開機清理工作: 還在 ($($task.State))，代表開機時沒跑完" } else { '開機清理工作: 不在(跑完了，或從沒建立)' }
    $work = "$env:SystemRoot\IMEPatch"
    if (Test-Path -LiteralPath $work) { Get-ChildItem -LiteralPath $work | ForEach-Object { "$work\$($_.Name)  $($_.LastWriteTime)" } } else { "$work 不存在" }
    $edge = @(Get-Process msedge -ErrorAction SilentlyContinue)
    if ($edge) { "Edge 執行中: $($edge.Count) 個處理序，最早開始於 $(($edge | Sort-Object StartTime | Select-Object -First 1).StartTime)" } else { 'Edge 沒有在執行' }
}

function Get-Checklist {
    "檢查時間: $(Get-Date)"
    ''
    '== 詞庫檔'
    Get-FileStatus
    $lex = Read-Lexicon
    $learned = @(Get-ChildItem -LiteralPath $user -File | Where-Object { $_.Extension -in '.DAT', '.UPT' } |
        ForEach-Object { @{ name = $_.Name; text = [Text.Encoding]::Unicode.GetString((Read-Shared $_.FullName)) } })
    foreach ($r in Read-Json 'rules') {
        ''
        "== 不要「$($r.from)」，要「$($r.to)」"
        $left = @(Find-Words $lex $r.from)
        $bad  = @($left | Where-Object { $r.match -ne 'whole' -or $_ -eq $r.from })
        $kept = @($left | Where-Object { $r.match -eq 'whole' -and $_ -ne $r.from })
        if ($bad) { "[NG] 詞庫還有: $($bad -join ' ')" } else { '[OK] 詞庫沒有要清的詞' }
        if ($kept) { "[注意] 刻意保留的較長詞: $($kept -join ' ')" }
        if (@(Find-Words $lex $r.to)) { "[OK] 詞庫有「$($r.to)」" } else { "[NG] 詞庫找不到「$($r.to)」" }
        $found = $false
        foreach ($f in $learned) {
            $c = Count-Text $f.text $r.from
            if ($c) { "[NG] 學習紀錄 $($f.name): $c 筆"; $found = $true }
        }
        if (-not $found) { '[OK] 學習紀錄(文字部分)沒有' }
    }
    ''
    Get-Diagnosis
    ''
    '沒檢查到的: TCLRN.IMD、IMTCV.IMD、實際打字結果'
}

$report = Get-Checklist
$report
$report | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'check.txt') -Encoding UTF8
