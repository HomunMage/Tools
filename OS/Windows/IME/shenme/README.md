# 什麼 instead of 甚麼

> Not tested on Windows.

* Every word containing 甚麼 (6, including 為甚麼). 甚至 is not affected.
* 甚麼 is overwritten with 什麼, so it is no longer offered as a word
* Rule: [words.json](words.json)
* The IME can still join 甚 + 麼 from single chars, and 甚 (`ㄕㄣˊ`) scored far above 什. [scores.json](scores.json) lowers 甚 (`28` -> `10`, same as [jiao](../jiao/))
* Build and apply: see [all changes together](../)
