# Microsoft Bopomofo: change built-in words

Example: typing `ㄋㄚˇㄒㄧㄝ` should give 哪些, not 那些. No other IME installed.

> Verified on a copy of the lexicon only. The reboot swap and the typing result on Windows are **not confirmed yet**.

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

### One entry per reading

* 80826 那些: next to 那怕 (哪怕), so ㄋㄚˇ (inferred)
* 80832 那些: next to 那麼, so ㄋㄚˋ
* 51323 哪些

### The patch

Same-length overwrite: put the char IDs of 哪些 into entry 80826. No offsets or IDs move.
2 bytes change (offset 221508: `E0 98` to `EA 42`), ㄋㄚˋ 那些 stays.

## Method for other words

1. Zip `DICTS\*.IMD` and analyze a copy
2. Decode, check common words come out right
3. Find the word ID for the wanted reading by its neighbours
4. Patch a copy, confirm only the expected bytes differ, record SHA256
5. Update `$shaOld` / `$shaNew` in the script
6. Apply, type to test, restore if wrong

IDs, offsets and hashes depend on the lexicon version.

## Make the new lexicon

<div class="load_as_code_session" data-url="make_patch.py">
  Loading content...
</div>

## Apply

Put the patched file, named `IMTCL.IMD`, next to the script (Microsoft's file, not kept in this repo).

1. Admin PowerShell: `.\patch_naxie.ps1`
2. **Restart** (not shut down)
3. Run `.\patch_naxie.ps1` again to put permissions back

Restore: same steps with `-Restore`. Original stays at `DICTS\IMTCL.IMD.bak`

<div class="load_as_code_session" data-url="patch_naxie.ps1">
  Loading content...
</div>

## Pitfalls

* Multi-line paste into PowerShell may join into one line: use a script file
* Browsers, editors, terminals keep the lexicon open, stopping IME processes is not enough: swap at reboot with `MoveFileEx`
* Set owner back to TrustedInstaller before restoring the DACL
* Rename then copy, don't overwrite in place (WinSxS hard link)
* Windows Update may restore the lexicon
* Learning history may override the lexicon (not verified)

<script src="https://posetmage.com/cdn/js/LoadAsCodeSession.js"></script>
