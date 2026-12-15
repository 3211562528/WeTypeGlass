import sys, struct
from pathlib import Path

p = Path(sys.argv[1])
data = bytearray(p.read_bytes())
u = lambda o: struct.unpack_from("<I", data, o)[0]
if u(0) != 0xFEEDFACF or u(4) != 0x100000C:
    raise SystemExit("Unexpected architecture")
n, size = u(16), u(20)
off = 32
sections = []
for i in range(n):
    cmd, sz = struct.unpack_from("<II", data, off)
    if sz < 8 or off + sz > 32 + size:
        raise SystemExit("Malformed header")
    if cmd == 0x19:
        for j in range(u(off + 64)):
            v = u(off + 72 + j * 80 + 48)
            if v:
                sections.append(v)
    off += sz
if off != 32 + size:
    raise SystemExit("Malformed command size")
name = b"@executable_path/../Frameworks/WeTypeCandidateGlass.dylib\0"
total = (24 + len(name) + 7) & ~7
new = struct.pack("<IIIIII", 12, total, 24, 0, 0, 0) + name
new = new.ljust(total, b"\0")
if not sections or off + total > min(sections) or any(data[off : off + total]):
    raise SystemExit("No unused header space")
data[off : off + total] = new
struct.pack_into("<II", data, 16, n + 1, size + total)
p.write_bytes(data)
