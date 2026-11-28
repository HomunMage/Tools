# Lower 教 for `ㄐㄧㄠˋ`

> Not tested on Windows.

Goal: single 教 far down the list; 教會, 教育 unchanged.

* `IMTCPH.IMD` at offset `697794 + 2*ID`: u16 reading, `initial<<11 | medial<<9 | final<<5 | tone<<2` (`ㄐㄧㄠˋ` = `62F0`)
* `IMTCT.IMD` table at `0x3000`, 8 bytes per word ID: low byte looks like the word score (inferred)
* 叫 16901 = `F6`, 教 23698 = `E8`: [make_patch_jiao.py](make_patch_jiao.py) changes it to `10`

The default score already ranks 叫 above 教, so if 教 still comes first, the cause is elsewhere (context model or learning history).

## Make the new lexicon

<div class="load_as_code_session" data-url="make_patch_jiao.py">
  Loading content...
</div>

## Apply

Put the patched file, named `IMTCT.IMD`, next to the script (Microsoft's file, not kept in this repo).

1. Admin PowerShell: `.\patch_jiao.ps1`
2. **Restart** (not shut down)
3. Run `.\patch_jiao.ps1` again to put permissions back

Restore: same steps with `-Restore`. Original stays at `DICTS\IMTCT.IMD.bak`

<div class="load_as_code_session" data-url="patch_jiao.ps1">
  Loading content...
</div>

<script src="https://posetmage.com/cdn/js/LoadAsCodeSession.js"></script>
