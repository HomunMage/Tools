# 哪些 instead of 那些

Example: typing `ㄋㄚˇㄒㄧㄝ` should give 哪些, not 那些. No other IME installed.

> Verified on a copy of the lexicon only. The reboot swap and the typing result on Windows are **not confirmed yet**.

### One entry per reading

* 80826 那些: next to 那怕 (哪怕), so ㄋㄚˇ (inferred)
* 80832 那些: next to 那麼, so ㄋㄚˋ
* 51323 哪些

### The patch

Same-length overwrite: put the char IDs of 哪些 into entry 80826. No offsets or IDs move.
2 bytes change (offset 221508: `E0 98` to `EA 42`), ㄋㄚˋ 那些 stays.

## Make the new lexicon

<div class="load_as_code_session" data-url="make_patch_which.py">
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

<script src="https://posetmage.com/cdn/js/LoadAsCodeSession.js"></script>
