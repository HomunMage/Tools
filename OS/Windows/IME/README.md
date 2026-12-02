# Microsoft Bopomofo: change built-in words

No other IME installed.

| Change | Rule (`rules.jsonl`) | Lexicon |
|---|---|---|
| `ㄋㄚˇㄒㄧㄝ` gives 哪些, not 那些 | [naxie/](naxie/) (own script, done first) | `IMTCL.IMD` |
| Single `ㄐㄧㄠˋ` ranks 教 low | `jiao` (score) | `IMTCT.IMD` |
| 什麼 instead of 甚麼; single `ㄕㄣˊ` ranks 甚 low | `shenme` (word, score) | `IMTCL.IMD`, `IMTCT.IMD` |
| 角色 instead of 腳色 | `jiaose` (word) | `IMTCL.IMD` |
| 一起 instead of 憶起 (回憶起 becomes 回一起) | `yiqi` (word) | `IMTCL.IMD` |
| 一次 instead of 依次 | `yici` (word) | `IMTCL.IMD` |
| 一樣 instead of 依樣; single `ㄧ` ranks 一 above 依 | `yiyang` (word, score) | `IMTCL.IMD`, `IMTCT.IMD` |

`rules.jsonl`: one JSON object per line.

* `{"type":"word","from":"依次","to":"一次","match":"whole"}`: overwrites every word equal to (`whole`) or containing (`contains`) `from` with `to`, same length. Only the changed chars get new IDs, with the same reading. The old spelling is also cleaned from learned phrases
* `{"type":"score","char":"教","code":"0x62F0","was":232,"score":16}`: sets the score byte of a single char in `IMTCT.IMD`. `code` = reading (`initial<<11 | medial<<9 | final<<5 | tone<<2`, `ㄐㄧㄠˋ` = `62F0`), `was` = byte expected (another lexicon version is refused). 叫 is `F6`, 教 was `E8`, now `10`. The byte can't go below 0, so for 依 vs 一 (both `00`) 一 is raised
* `name` and `reading` are only labels

## Build and apply all together

1. `python3 build.py <folder with IMTCL.IMD (哪些 applied), IMTCT.IMD, IMTCPH.IMD>` fills `.tmp/_copy/`
2. Copy `.tmp/_copy/` to Windows, wait for the copy to finish, double-click `apply.bat`
3. Press Y to **restart**. Permissions are put back at startup (task `IMEPatchFinish`)

The package was applied on Windows, and 叫 now ranks before 教. It starts from Microsoft's original lexicons (哪些 included); `restore.bat` goes back to them. Earlier builds are upgraded directly. 甚 / 一 scores and the startup cleanup of learned phrases are not confirmed yet. A different lexicon version is refused and nothing changes.

* `check.bat`: read-only checklist per word, also saved as `check.txt`, with a diagnosis section (file times, the startup task)
* Learned phrases (`TCHFT*.DAT`) with the old spellings are rewritten at startup, before sign-in (rules: `rules.json`). Auto-learning stays on
* `clean_learning.bat` (no restart, not as administrator): force-closes every program using the IME (Edge too), then rewrites the learned phrases. A running IME writes its old memory back, so it must not be running

To add a word, add a line to `rules.jsonl`.

## How it works

Lexicons are in `C:\Windows\IME\IMETC\DICTS\`

* `IMTCL.IMD`: word list (`IMEWDLEX`)
* `IMTCPH.IMD`: holds the char ID to Unicode table, at `0x9AEF0`
* `IMTCT.IMD`: language model keyed by word ID (inferred: same vocabulary count). The IME also joins single chars (甚 + 麼, 依 + 樣), ranked by the score byte here

Words are not stored as Big5 / UTF-16 strings, so searching the text does not find them.

### IMTCL.IMD layout (little-endian)

* `0x28`: number of word-length groups n (= 9)
* `0x80`: u32 x (n+1), start of each group, in u16 units
* next: u32 x (n+1), first word ID of each group (minus 1)
* next (`0xD0`): word data, a word of length L is L u16 char IDs (from `0x1900`)

## Files to copy for analysis

| From (Windows) | Into zip folder | Files |
|---|---|---|
| `C:\Windows\IME\IMETC\DICTS\` | `system\` | `*.IMD`: `IMTCL` word list, `IMTCPH` char table, `IMTCT` language model |
| `%APPDATA%\Microsoft\IME\15.0\IMETC\` | `user\` | `TCEUDP.UPT` user phrases, `TCLRN.IMD` learning history, `TCHFT*.DAT` |

PowerShell: `cd` into the package folder (the `.tmp` you copied to Windows) first. It makes `zhuyin_dicts.zip` there, nothing on the Desktop:

```powershell
$out = "$env:TEMP\zhuyin_dicts"
New-Item -ItemType Directory -Force "$out\system", "$out\user" | Out-Null
Copy-Item C:\Windows\IME\IMETC\DICTS\*.IMD "$out\system"
$user = "$env:APPDATA\Microsoft\IME\15.0\IMETC"
Copy-Item "$user\TC*.UPT", "$user\TC*.DAT", "$user\TC*.IMD" "$out\user"
Compress-Archive -Force "$out\*" "$PWD\zhuyin_dicts.zip"
```

The `user\` files hold your own typing history, and the system files are Microsoft's: keep both out of this repo.

## Method for other words

1. Copy the files above and analyze a copy
2. Decode, check common words come out right
3. Find the word ID for the wanted reading by its neighbours
4. Patch a copy, confirm only the expected bytes differ, record SHA256
5. Update `$shaOld` / `$shaNew` in the script
6. Apply, type to test, restore if wrong

IDs, offsets and hashes depend on the lexicon version.

## Pitfalls

* A char ID means char **and** reading: write the ID with the same reading, or the word changes pronunciation (this broke 角色 once)
* Multi-line paste into PowerShell may join into one line: use a script file
* Browsers, editors, terminals keep the lexicon open, stopping IME processes is not enough: swap at reboot with `MoveFileEx`
* Set owner back to TrustedInstaller before restoring the DACL
* Rename then copy, don't overwrite in place (WinSxS hard link)
* Windows Update may restore the lexicon
* "File in use" on a package file: still copying, syncing or being scanned. Wait, then run again
* Learned phrases (`TCHFTL.DAT`) keep old spellings such as 是甚麼: the IME writes its in-memory copy back, so edit them only before sign-in (`apply_all.ps1` does at startup). Not tested
