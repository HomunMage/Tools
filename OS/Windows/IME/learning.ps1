# 微軟注音: 學習紀錄(每個使用者的 TCHFT*.DAT)裡的舊詞清理。apply_all.ps1 和 clean_learning.ps1 共用
function Get-Rules { $r = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'rules.json') -Raw -Encoding UTF8 | ConvertFrom-Json; @($r) }

# 輸入法執行中會把記憶體裡的內容寫回去，所以要在沒有程式使用輸入法時改(開機時，或 clean_learning.bat 關掉它們之後)
function Get-LearningFiles {
    Get-ChildItem -Path "$env:SystemDrive\Users\*\AppData\Roaming\Microsoft\IME\15.0\IMETC" -Filter 'TCHFT*.DAT' -File -ErrorAction SilentlyContinue |
        Where-Object Extension -eq '.DAT'
}

# 舊詞原地換成新詞(長度相同，UTF-16)。回傳改了幾處；$commit 才寫檔(先備份成 *.bak_時間)
function Edit-Learning($path, $rules, [bool]$commit) {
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
    if ($commit -and $count) {
        Copy-Item -LiteralPath $path "$path.bak_$(Get-Date -Format yyyyMMddHHmmss)"
        [IO.File]::WriteAllBytes($path, $bytes)
    }
    $count
}

function Test-Learning {
    $rules = Get-Rules
    foreach ($f in Get-LearningFiles) { if ((Edit-Learning $f.FullName $rules $false) -gt 0) { return $true } }
    $false
}

function Clear-Learning {
    $rules = Get-Rules
    foreach ($f in Get-LearningFiles) {
        try { "$($f.FullName): 改了 $(Edit-Learning $f.FullName $rules $true) 處" } catch { Write-Warning "學習紀錄沒改成: $($f.FullName) $_" }
    }
}
