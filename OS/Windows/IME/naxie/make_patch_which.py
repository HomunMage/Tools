# Run in a folder holding IMTCL.IMD and IMTCPH.IMD; writes IMTCL.new
import struct, hashlib

L = open('IMTCL.IMD', 'rb').read()
P = open('IMTCPH.IMD', 'rb').read()
n = struct.unpack_from('<I', L, 0x28)[0]
off = struct.unpack_from('<%dI' % (n + 1), L, 0x80)
ids = struct.unpack_from('<%dI' % (n + 1), L, 0x80 + 4 * (n + 1))
data = 0x80 + 8 * (n + 1)
chars = struct.unpack_from('<38202H', P, 0x9AEF0)

words = {}  # 詞 ID -> (詞, 檔案位移, 詞長)
for ln in range(1, n + 1):
    for i in range((off[ln] - off[ln - 1]) // ln):
        o = data + 2 * (off[ln - 1] + i * ln)
        cs = struct.unpack_from('<%dH' % ln, L, o)
        w = ''.join(chr(chars[c - 0x1900]) if 0 <= c - 0x1900 < len(chars) else '?' for c in cs)
        words[ids[ln - 1] - 1 + i] = (w, o, ln)

def find(w):
    return [i for i, v in words.items() if v[0] == w]

for w in ('那些', '哪些'):
    for i in find(w):
        print(w, i, [words[j][0] for j in range(i, i + 7)])

def patch(target_id, source_id):
    (_, t, tl), (_, s, sl) = words[target_id], words[source_id]
    assert tl == sl, '只能換成同字數的詞'
    new = bytearray(L)
    new[t:t + 2 * tl] = L[s:s + 2 * sl]
    open('IMTCL.new', 'wb').write(new)
    print('old', hashlib.sha256(L).hexdigest().upper())
    print('new', hashlib.sha256(new).hexdigest().upper())
    print('diff', [(i, hex(new[i])) for i in range(len(L)) if L[i] != new[i]])

patch(80826, 51323)
