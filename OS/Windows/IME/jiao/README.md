# Lower 教 for `ㄐㄧㄠˋ`

Goal: single 教 far down the list; 教會, 教育 unchanged. **Works on Windows** (叫 comes first).

* `IMTCPH.IMD` at offset `697794 + 2*ID`: u16 reading, `initial<<11 | medial<<9 | final<<5 | tone<<2` (`ㄐㄧㄠˋ` = `62F0`)
* `IMTCT.IMD` table at `0x3000`, 8 bytes per word ID: the low byte is the score (inferred, confirmed by this change)
* 叫 16901 = `F6`, 教 23698 = `E8`: [scores.json](scores.json) sets it to `10`
* Rule fields: `code` = reading, `was` = the byte expected (a different lexicon version is refused), `score` = new byte

Build and apply: see [all changes together](../)
