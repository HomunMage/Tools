# 一樣 instead of 依樣

> Not tested on Windows.

* Only the word 依樣. 依樣畫葫蘆 stays.
* 依樣 is overwritten with 一樣, so it is no longer offered as a word
* Rule: [words.json](words.json)
* 依 and 一 (both `ㄧ`) had the same score `00`, so typing `ㄧ` could give 依. The score byte can't go below 0, so [scores.json](scores.json) raises 一 to `F0`
* Build and apply: see [all changes together](../)
