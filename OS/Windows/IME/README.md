# Microsoft Bopomofo: change built-in words

No other IME installed.

| Change | Folder | Lexicon |
|---|---|---|
| `ㄋㄚˇㄒㄧㄝ` gives 哪些, not 那些 | [naxie](naxie/) | `IMTCL.IMD` |
| Single `ㄐㄧㄠˋ` ranks 教 low | [jiao](jiao/) | `IMTCT.IMD` |
| 什麼 instead of 甚麼 | [shenme](shenme/) | `IMTCL.IMD` |
| 角色 instead of 腳色 | [jiaose](jiaose/) | `IMTCL.IMD` |
| 一起 instead of 憶起 | [yiqi](yiqi/) | `IMTCL.IMD` |
| 一樣 instead of 依樣 | [yiyang](yiyang/) | `IMTCL.IMD` |

## Build and apply all together

1. `python3 build.py <folder with IMTCL.IMD (哪些 applied), IMTCT.IMD, IMTCPH.IMD>` makes two packages

| Package | For | `restore.bat` goes back to |
|---|---|---|
| `.tmp.new/` | a new PC with Microsoft's original lexicons, 哪些 included | original |
| `.tmp/` | a PC that already has the [哪些 patch](naxie/) | 哪些 only |

2. Copy the whole folder to Windows, wait for the copy to finish, double-click `apply.bat`
3. Press Y to **restart**. Permissions are put back at startup (task `IMEPatchFinish`)

Both packages were applied on Windows. A different lexicon version is refused and nothing changes.

* `check.bat`: read-only checklist per word, also saved as `check.txt`
* `fix_learning.bat` (not as administrator, not tested): if `check.bat` lists learned phrases, rewrites them. Auto-learning stays on. Sign out and in afterwards

To add a word, add a folder with a `words.json`.

## How it works

Lexicons are in `C:\Windows\IME\IMETC\DICTS\`

* `IMTCL.IMD`: word list (`IMEWDLEX`)
* `IMTCPH.IMD`: holds the char ID to Unicode table, at `0x9AEF0`
* `IMTCT.IMD`: language model keyed by word ID (inferred: same vocabulary count)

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

PowerShell, makes `zhuyin_dicts.zip` on the Desktop (not tested):

```powershell
$out = "$env:TEMP\zhuyin_dicts"
New-Item -ItemType Directory -Force "$out\system", "$out\user" | Out-Null
Copy-Item C:\Windows\IME\IMETC\DICTS\*.IMD "$out\system"
$user = "$env:APPDATA\Microsoft\IME\15.0\IMETC"
Copy-Item "$user\TC*.UPT", "$user\TC*.DAT", "$user\TC*.IMD" "$out\user"
Compress-Archive -Force "$out\*" "$([Environment]::GetFolderPath('Desktop'))\zhuyin_dicts.zip"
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
* Learned phrases (`TCHFTL.DAT`) keep old spellings such as 是甚麼: `fix_learning.bat` rewrites only the words in `*/words.json` (not tested)
