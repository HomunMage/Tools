# Usage: python3 build.py <folder with IMTCL.IMD (哪些 applied), IMTCT.IMD, IMTCPH.IMD>
# Merges every */words.json (IMTCL) and the jiao change (IMTCT) into .tmp/
import glob, hashlib, json, os, shutil, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '.tmp')
sys.path.insert(0, os.path.join(HERE, 'jiao'))
sys.dont_write_bytecode = True
from make_patch_jiao import lower_score

CHAR_TABLE, CHAR_COUNT, FIRST_CHAR_ID = 0x9AEF0, 38202, 0x1900


def read(path):
    with open(path, 'rb') as f:
        return f.read()


def write(path, content):
    with open(path, 'wb') as f:
        f.write(content)


def sha256(content):
    return hashlib.sha256(content).hexdigest().upper()


def load_chars(phonetic):
    """Characters in char ID order, from IMTCPH.IMD."""
    return [chr(c) for c in struct.unpack_from('<%dH' % CHAR_COUNT, phonetic, CHAR_TABLE)]


def iter_words(lexicon, chars):
    """Yield (offset, word) for every word of two or more chars in IMTCL.IMD."""
    n = struct.unpack_from('<I', lexicon, 0x28)[0]
    starts = struct.unpack_from('<%dI' % (n + 1), lexicon, 0x80)
    data = 0x80 + 8 * (n + 1)
    for length in range(2, n + 1):
        for i in range((starts[length] - starts[length - 1]) // length):
            offset = data + 2 * (starts[length - 1] + i * length)
            ids = struct.unpack_from('<%dH' % length, lexicon, offset)
            yield offset, ''.join(chars[c - FIRST_CHAR_ID] if 0 <= c - FIRST_CHAR_ID < len(chars) else '?' for c in ids)


def load_rules():
    rules = []
    for path in sorted(glob.glob(os.path.join(HERE, '*', 'words.json'))):
        with open(path, encoding='utf-8') as f:
            rule = json.load(f)
        assert len(rule['from']) == len(rule['to']), 'length must match: ' + path
        rules.append(rule)
    return rules


def matches(rule, word):
    return word == rule['from'] if rule['match'] == 'whole' else rule['from'] in word


def patch_words(lexicon, phonetic, rules):
    """Return a patched copy of IMTCL.IMD."""
    chars = load_chars(phonetic)
    char_ids = {c: FIRST_CHAR_ID + i for i, c in enumerate(chars)}
    new = bytearray(lexicon)
    used = set()
    for offset, word in iter_words(lexicon, chars):
        fixed = word
        for k, rule in enumerate(rules):
            if matches(rule, word):
                fixed = fixed.replace(rule['from'], rule['to'])
                used.add(k)
        if fixed != word:
            struct.pack_into('<%dH' % len(fixed), new, offset, *(char_ids[c] for c in fixed))
            print(word, '->', fixed)
    assert len(used) == len(rules), 'a rule matched nothing: wrong or already patched lexicon'
    return bytes(new)


def write_package(patches):
    """patches: {name: (old content, new content)}"""
    os.makedirs(OUT, exist_ok=True)
    manifest = []
    for name, (old, new) in patches.items():
        write(os.path.join(OUT, name + '.IMD'), new)
        manifest.append({'name': name, 'old': sha256(old), 'new': sha256(new)})
    with open(os.path.join(OUT, 'manifest.json'), 'w') as f:
        json.dump(manifest, f, indent=1)
    shutil.copy(os.path.join(HERE, 'apply_all.ps1'), OUT)


def main(folder):
    lexicon, lm, phonetic = (read(os.path.join(folder, n)) for n in ('IMTCL.IMD', 'IMTCT.IMD', 'IMTCPH.IMD'))
    write_package({
        'IMTCL': (lexicon, patch_words(lexicon, phonetic, load_rules())),
        'IMTCT': (lm, lower_score(lm, phonetic)),
    })
    print('written to', OUT)


if __name__ == '__main__':
    main(sys.argv[1])
