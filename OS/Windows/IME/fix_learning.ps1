# 只改學習紀錄裡下面 $rules 列的詞(例: 是甚麼 -> 是什麼)，其他學到的詞不動。自動學習不用關。
# 不要用系統管理員執行。改過的檔會先備份成 *.bak_時間
$ErrorActionPreference = 'Stop'
$dir   = "$env:APPDATA\Microsoft\IME\15.0\IMETC"
$rules = '@RULES@' | ConvertFrom-Json   # build.py 填入
$stamp = Get-Date -Format yyyyMMddHHmmss

function Edit-File($path) {
    $bytes = [IO.File]::ReadAllBytes($path)
    $count = 0
    foreach ($r in $rules) {
        $text = [Text.Encoding]::Unicode.GetString($bytes)
        $new  = [Text.Encoding]::Unicode.GetBytes($r.to)
        $i = $text.IndexOf($r.from, [StringComparison]::Ordinal)
        while ($i -ge 0) {
            $end = $i + $r.from.Length
            $whole = $i -gt 0 -and $text[$i - 1] -eq [char]0 -and $end -lt $text.Length -and $text[$end] -eq [char]0
            if ($r.match -ne 'whole' -or $whole) { [Array]::Copy($new, 0, $bytes, 2 * $i, $new.Length); $count++ }
            $i = $text.IndexOf($r.from, $end, [StringComparison]::Ordinal)
        }
    }
    if ($count) {
        Copy-Item -LiteralPath $path "$path.bak_$stamp"
        [IO.File]::WriteAllBytes($path, $bytes)
    }
    "$(Split-Path $path -Leaf): 改了 $count 處"
}

foreach ($f in Get-ChildItem -LiteralPath $dir -Filter 'TCHFT*.DAT' | Where-Object Extension -eq '.DAT') {
    try { Edit-File $f.FullName }
    catch { Write-Warning "$($f.Name) 沒改成(使用中?)，請重新登入後再執行: $_" }
}
'完成。請登出再登入，然後打字測試。'
