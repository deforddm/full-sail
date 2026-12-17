"""Build FullSail.exe from the Godot 4.7.2 Windows runtime inside Hethra.exe.
Replaces the embedded pack with one holding this project's files.
usage: make_windows_build.py <Hethra.exe> <project dir> <out exe> [<out update pack>]"""
import struct, sys, os, hashlib
src, proj, out = sys.argv[1:4]
data = open(src, 'rb').read()
size = len(data)
assert data[-4:] == b'GDPC'
old_len = struct.unpack('<Q', data[-12:-4])[0]
start = size - 12 - old_len
header = bytearray(data[start:start + 112])
assert header[:4] == b'GDPC' and struct.unpack('<I', header[4:8])[0] == 4
BASE = 112
files = []
for root, dirs, names in os.walk(proj):
    dirs[:] = sorted(d for d in dirs if not d.startswith('.'))
    for n in sorted(names):
        full = os.path.join(root, n)
        rel = os.path.relpath(full, proj).replace(os.sep, '/')
        if rel.startswith('.') or rel.startswith('tools/') or rel.startswith('update/') or rel.endswith('.md') or rel.endswith('.zip'):
            continue
        files.append((rel, open(full, 'rb').read()))
files.append(('.godot/global_script_class_cache.cfg', b'list=Array[Dictionary]([])\n'))
files.sort()
blob = bytearray()
entries = []
for rel, content in files:
    while len(blob) % 16:
        blob.append(0)
    entries.append((rel, len(blob), len(content), hashlib.md5(content).digest()))
    blob += content
while len(blob) % 16:
    blob.append(0)
dir_off = BASE + len(blob)
d = bytearray(struct.pack('<I', len(entries)))
for rel, off, sz, md5 in entries:
    raw = rel.encode()
    pad = (4 - len(raw) % 4) % 4
    raw += b'\0' * pad
    d += struct.pack('<I', len(raw)) + raw + struct.pack('<QQ', off, sz) + md5 + struct.pack('<I', 0)
struct.pack_into('<QQ', header, 24, BASE, dir_off)
pck = bytes(header) + bytes(blob) + bytes(d)
while (len(pck) + 12) % 32:
    pck += b'\0'
exe = bytearray(data[:start]) + pck + struct.pack('<Q', len(pck)) + b'GDPC'
# patch the "pck" PE section's raw size
pe = struct.unpack_from('<I', exe, 0x3c)[0]
nsec = struct.unpack_from('<H', exe, pe + 6)[0]
optsz = struct.unpack_from('<H', exe, pe + 20)[0]
secoff = pe + 24 + optsz
done = False
for i in range(nsec):
    o = secoff + i * 40
    if bytes(exe[o:o + 8]).rstrip(b'\0') == b'pck':
        assert struct.unpack_from('<I', exe, o + 20)[0] == start
        struct.pack_into('<I', exe, o + 16, len(pck) + 12)
        done = True
assert done
open(out, 'wb').write(exe)
if len(sys.argv) > 4:
    open(sys.argv[4], 'wb').write(pck)
print('wrote', out, len(exe), 'bytes;', len(entries), 'files:', [e[0] for e in entries])
