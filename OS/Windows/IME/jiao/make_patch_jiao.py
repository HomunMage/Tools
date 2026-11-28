# Run in a folder holding the original IMTCT.IMD and IMTCPH.IMD; writes IMTCT.new
# Lowers the score of the single char 教 (ㄐㄧㄠˋ). Words such as 教會, 教育 are other entries.
import hashlib, struct

WORD_ID = 23698           # 教 ㄐㄧㄠˋ (23697 is ㄐㄧㄠ, untouched)
READING = 0x62F0          # ㄐㄧㄠˋ
READING_TABLE = 697794    # in IMTCPH.IMD, u16 per word ID
OLD_SCORE = 0xE8
NEW_SCORE = 0x10          # 叫 is 0xF6


def score_offset(lm):
    """Offset of the score byte: unigram table, 8 bytes per word ID."""
    return struct.unpack_from('<I', lm, 0x24)[0] + 8 * WORD_ID


def lower_score(lm, phonetic):
    """Return a patched copy of IMTCT.IMD."""
    reading = struct.unpack_from('<H', phonetic, READING_TABLE + 2 * WORD_ID)[0]
    assert reading == READING, 'ID is not ㄐㄧㄠˋ: different lexicon version'
    pos = score_offset(lm)
    assert lm[pos] == OLD_SCORE, 'unexpected score: different lexicon version or already patched'
    new = bytearray(lm)
    new[pos] = NEW_SCORE
    return bytes(new)


def main():
    with open('IMTCT.IMD', 'rb') as f:
        lm = f.read()
    with open('IMTCPH.IMD', 'rb') as f:
        phonetic = f.read()
    new = lower_score(lm, phonetic)
    with open('IMTCT.new', 'wb') as f:
        f.write(new)
    print('old', hashlib.sha256(lm).hexdigest().upper())
    print('new', hashlib.sha256(new).hexdigest().upper())
    print('diff', score_offset(lm), hex(OLD_SCORE), '->', hex(NEW_SCORE))


if __name__ == '__main__':
    main()
