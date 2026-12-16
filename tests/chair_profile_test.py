import pathlib
import struct
import sys
import zlib

root = pathlib.Path(__file__).resolve().parents[1]
sys.path.insert(0, str(root / "tools"))
import e3ds_models as models

for key in ("cad56bab3abf6692780c1bd36e5aaf81", "2360b3e26643d16590ca37780f1884c4"):
    blob = zlib.decompress((root / "gen3/e3ds" / (key + ".models.bin")).read_bytes())
    offset = blob.index(b"MODL") + 8
    count, = struct.unpack_from("<H", blob, offset)
    offset += 2
    parts = []
    for _ in range(count):
        w, h, _, flags = struct.unpack_from("<BBHB", blob, offset)
        height = blob[offset + 5]
        offset += 5 + w*h*4 + (8 if flags & 2 else 0)
        n, = struct.unpack_from("<H", blob, offset)
        offset += 2
        vertices = list(models.VFMT.iter_unpack(blob[offset:offset + n*11]))
        offset += n*11
        q, = struct.unpack_from("<H", blob, offset)
        offset += 2 + q*8
        t, = struct.unpack_from("<H", blob, offset)
        offset += 2 + t*6
        if w == h == 1 and q+t in (11, 45, 33, 44) and height in (6, 7, 15):
            assert max(v[1] for v in vertices) == height * 32
            parts.append(height)
    assert sorted(parts) == [6, 7, 7, 15, 15, 15], (key, parts)

seat = [(32, y*32, 320, 6, 7, 255) for y in (-1, 0, 2, 3, 5)]
raised, h = models.chair_profile(seat, 44, 5)
assert h == 7 and raised[-1][1] == 224 and raised[0] == seat[0]
assert models.chair_profile(seat, 40, 5) == (seat, 5)
assert all(a[0] == b[0] and a[2:] == b[2:] for a, b in zip(seat, raised))
print("PASS chair profiles")
