# Usage: python3 build.py <folder with IMTCL.IMD (哪些 applied), IMTCT.IMD, IMTCPH.IMD>
# Merges rules.jsonl (words for IMTCL, scores for IMTCT) into .tmp/_copy/
# Copy that folder to Windows: it starts from Microsoft's original lexicons (哪些 included)
import glob, hashlib, json, os, shutil, struct, sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '.tmp', '_copy')
sys.dont_write_bytecode = True

CHAR_TABLE, CHAR_COUNT, FIRST_CHAR_ID = 0x9AEF0, 38202, 0x1900
READING_OF_CHAR_ID = 0xAD968  # u16 per char ID
READING_OF_WORD_ID = 697794   # u16 per word ID, in IMTCPH.IMD
# Microsoft's IMTCL.IMD before the 哪些 patch (shaOld in naxie/patch_naxie.ps1)
ORIGINAL_IMTCL = '22DCDC3B4576E50CC825ACC03E5C956904842F9E6FE75526F2032925E25E1AF0'
# Earlier builds that may be installed: apply_all.ps1 replaces them directly
PREVIOUS = {
    'IMTCL': ['80C51307794DEB815AA14E42F330D9339CC6F16FCEE95CE78FD37840E0CCF2D2',
              '4F3A69FD7A72B1F3F126531D244B11A4A3380F4C7B856EBE6B3352C4B08E9E1D',
              'F08AB1A1C4AA53B947C541C13C5A160A7D41A4900F8DE4BE11136787C1413131'],  # earlier builds
    'IMTCT': ['F20107B14A3FE801A55CB3418937B6BDCFF9CE9B6F1BFE8EC4CEC7A9A5C2A4B6'],  # only 教 lowered
}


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


def load_char_ids(phonetic, chars):
    """A char ID is a (char, reading) pair: {(char, reading): ID}"""
    readings = struct.unpack_from('<%dH' % CHAR_COUNT, phonetic, READING_OF_CHAR_ID)
    return {(c, r): FIRST_CHAR_ID + i for i, (c, r) in enumerate(zip(chars, readings))}, readings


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


def load_jsonl(kind):
    """Rules of one type from rules.jsonl, one JSON object per line."""
    with open(os.path.join(HERE, 'rules.jsonl'), encoding='utf-8') as f:
        rules = [json.loads(line) for line in f if line.strip()]
    return [rule for rule in rules if rule['type'] == kind]


def load_rules():
    rules = load_jsonl('word')
    for rule in rules:
        assert len(rule['from']) == len(rule['to']), 'length must match: ' + rule['from']
    return rules


def load_scores():
    return load_jsonl('score')


def matches(rule, word):
    return word == rule['from'] if rule['match'] == 'whole' else rule['from'] in word


def patch_words(lexicon, phonetic, rules):
    """Return a patched copy of IMTCL.IMD."""
    chars = load_chars(phonetic)
    char_ids, readings = load_char_ids(phonetic, chars)
    new = bytearray(lexicon)
    used = set()
    for offset, word in iter_words(lexicon, chars):
        fixed = word
        for k, rule in enumerate(rules):
            if matches(rule, word):
                fixed = fixed.replace(rule['from'], rule['to'])
                used.add(k)
        if fixed != word:
            for pos, (a, b) in enumerate(zip(word, fixed)):
                if a == b:
                    continue          # unchanged chars keep their ID
                at = offset + 2 * pos
                reading = readings[struct.unpack_from('<H', lexicon, at)[0] - FIRST_CHAR_ID]
                assert (b, reading) in char_ids, f'{word}: {b} has no ID with the reading of {a}'
                struct.pack_into('<H', new, at, char_ids[b, reading])
            print(word, '->', fixed)
    assert len(used) == len(rules), 'a rule matched nothing: wrong or already patched lexicon'
    return bytes(new)


def single_word_ids(lexicon, phonetic):
    """{(char, reading): word ID} for single chars. Word IDs follow the single-char group of IMTCL.IMD."""
    chars = load_chars(phonetic)
    _, readings = load_char_ids(phonetic, chars)
    n = struct.unpack_from('<I', lexicon, 0x28)[0]
    first_id = struct.unpack_from('<I', lexicon, 0x80 + 4 * (n + 1))[0]
    data = 0x80 + 8 * (n + 1)
    ids = {}
    for k, char_id in enumerate(struct.unpack_from('<%dH' % CHAR_COUNT, lexicon, data)):
        i = char_id - FIRST_CHAR_ID
        word_id = first_id - 1 + k
        if struct.unpack_from('<H', phonetic, READING_OF_WORD_ID + 2 * word_id)[0] == readings[i]:
            ids[chars[i], readings[i]] = word_id
    return ids


def patch_scores(lm, lexicon, phonetic, rules):
    """Return a patched copy of IMTCT.IMD: set the score byte of single chars.
    The unigram table has 8 bytes per word ID; the low byte is the score (inferred, 教 worked)."""
    ids = single_word_ids(lexicon, phonetic)
    table = struct.unpack_from('<I', lm, 0x24)[0]
    new = bytearray(lm)
    for rule in rules:
        key = rule['char'], int(rule['code'], 16)
        assert key in ids, '%s %s is not in this lexicon version' % (rule['char'], rule['reading'])
        pos = table + 8 * ids[key]
        assert lm[pos] == rule['was'], 'unexpected score of %s: different lexicon version' % rule['char']
        new[pos] = rule['score']
        print(rule['char'], rule['reading'], 'word ID', ids[key], hex(rule['was']), '->', hex(rule['score']))
    return bytes(new)


def write_package(out, patches, installed={}, previous={}):
    """patches: {name: (input content, new content)}
    installed: {name: hash expected on the PC}, if it is not the input"""
    os.makedirs(out, exist_ok=True)
    manifest = []
    for name, (old, new) in patches.items():
        write(os.path.join(out, name + '.IMD'), new)
        manifest.append({'name': name, 'old': installed.get(name) or sha256(old), 'new': sha256(new),
                         'previous': previous.get(name, [])})
    with open(os.path.join(out, 'manifest.json'), 'w') as f:
        json.dump(manifest, f, indent=1)
    for name in ('apply_all.ps1', 'learning.ps1', 'apply.bat', 'restore.bat', 'check.bat', 'clean_learning.ps1', 'clean_learning.bat'):
        shutil.copy(os.path.join(HERE, name), out)
    with open(os.path.join(out, 'rules.json'), 'w', encoding='utf-8') as f:
        json.dump(load_rules(), f, ensure_ascii=False, indent=1)
    # check.ps1 runs standalone: its data is written inside
    embed = {'@MANIFEST@': json.dumps(manifest), '@RULES@': json.dumps(load_rules(), ensure_ascii=False)}
    for name in ('check.ps1',):
        script = read(os.path.join(HERE, name)).decode('utf-8')
        for mark, value in embed.items():
            assert "'" not in value
            script = script.replace(mark, value)
        write(os.path.join(out, name), script.encode('utf-8'))


def main(folder):
    lexicon, lm, phonetic = (read(os.path.join(folder, n)) for n in ('IMTCL.IMD', 'IMTCT.IMD', 'IMTCPH.IMD'))
    patches = {
        'IMTCL': (lexicon, patch_words(lexicon, phonetic, load_rules())),
        'IMTCT': (lm, patch_scores(lm, lexicon, phonetic, load_scores())),
    }
    write_package(OUT, patches, installed={'IMTCL': ORIGINAL_IMTCL}, previous=PREVIOUS)
    print('written to', OUT)


if __name__ == '__main__':
    main(sys.argv[1])
