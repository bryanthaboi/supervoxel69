"""Building kit for the FRLG specs: see .bazinga/voxel/FRLG_SPEC_GUIDE.md."""

import math

from voxel_building import (Band, HipRoof, Prism, Proj, Strip, Tile, Mesh, PlanPrism, clip, emit_prism, strip_face,
                            SHADE_ART, SHADE_BACK, SHADE_EAST, SHADE_WEST)

ROOF_SHAPES = ("flat_angled", "flat", "hip", "gable")


class FlatAngledRoof:
    def __init__(self, name, x0, x1, xa, xb, zf, zb, yl, yt, top, end_rows):
        self.name = name
        self.x0, self.x1, self.xa, self.xb = float(x0), float(x1), float(xa), float(xb)
        self.zf, self.zb, self.yl, self.yt = float(zf), float(zb), float(yl), float(yt)
        self.top, self.end_rows = top, end_rows

    def section(self):
        return [(self.x0, self.yl), (self.x1, self.yl), (self.xb, self.yt), (self.xa, self.yt)]

    def _held(self, mesh, quad, normal, shade, tag):
        shift, lo_u, hi_u = getattr(self, "_u", (0.0, -1e9, 1e9))
        lo, hi = self.end_rows
        poly = [p + (p[2] - p[1],) for p in quad]
        bands = ((None, lo, lo), (lo, hi, None), (hi, None, hi - 0.001))
        for a, b, held in bands:
            piece = poly
            if a is not None:
                piece = clip(piece, 3, a, True)
            if b is not None and len(piece) >= 3:
                piece = clip(piece, 3, b, False)
            if len(piece) < 3:
                continue
            pts = [(x, y, z, min(max(x + shift, lo_u), hi_u), w if held is None else held)
                   for (x, y, z, w) in piece]
            mark = "~proj" if held is None else "~clamp"
            for k in range(1, len(pts) - 1):
                PlanPrism._tri(mesh, (pts[0], pts[k], pts[k + 1]), normal, shade, tag + mark)

    def emit(self, mesh):
        x0, x1, xa, xb = self.x0, self.x1, self.xa, self.xb
        zf, zb, yl, yt = self.zf, self.zb, self.yl, self.yt
        n = self.name
        strip_face(mesh, [(xa, yt, zf), (xb, yt, zf), (xb, yt, zb), (xa, yt, zb)],
                   (0, yt, zf), (1, 0, 0), (0.0, 0.0, -1.0), self.top, SHADE_ART, n + ".top")
        for (ea, eb), shade, tag, shift in ((((x0, yl), (xa, yt)), SHADE_WEST, ".end_w", xa - x0),
                                            (((xb, yt), (x1, yl)), SHADE_EAST, ".end_e", xb - x1)):
            (pa, ya), (pb, yb) = ea, eb
            L = math.hypot(pb - pa, yb - ya)
            nx, ny = (yb - ya) / L, -(pb - pa) / L
            if ny < 0:
                nx, ny = -nx, -ny
            quad = [(pa, ya, zf), (pb, yb, zf), (pb, yb, zb), (pa, ya, zb)]
            if self.top.repeat and self.top.repeat[1] - self.top.repeat[0] >= 4:
                edge = xa if shift > 0 else xb
                side = Mesh()
                across = (-1, -1 if shift > 0 else 1, 0)
                strip_face(side, quad, (2 * edge, yt, zf), across, (0, 0, -1),
                           self.top, shade, n + tag)
                for tri, tone, label in side.tris:
                    PlanPrism._tri(mesh, tri, (nx, ny, 0.0), tone, label)
                continue
            self._u = (shift, xa, xb)
            self._held(mesh, quad, (nx, ny, 0.0), shade, n + tag)
        sec = self.section()
        front = [(x, y, zf, x, zf - y) for (x, y) in sec]
        for k in range(1, len(front) - 1):
            PlanPrism._tri(mesh, (front[0], front[k], front[k + 1]), (0.0, 0.0, 1.0), SHADE_ART, n + ".front~proj")
        back = [(x, y, zb, x, zf - y) for (x, y) in sec]
        flat = Mesh()
        flat.poly(back, SHADE_BACK, n + ".back")
        for (tri, shade, tag) in flat.tris:
            PlanPrism._tri(mesh, tri, (0.0, 0.0, -1.0), shade, tag)


def bevel_face(mesh, p, q, y0, y1, normal, tag):
    (xa, za), (xb, zb) = sorted((tuple(map(float, p)), tuple(map(float, q))))
    xs = [xa] + [float(x) for x in range(int(math.floor(xa)) + 1, int(math.ceil(xb)))] + [xb]
    for u0, u1 in zip(xs, xs[1:]):
        if u1 - u0 < 1e-6:
            continue
        z0 = za + (zb - za) * (u0 - xa) / (xb - xa)
        z1 = za + (zb - za) * (u1 - xa) / (xb - xa)
        zc = (z0 + z1) / 2.0
        base = math.floor(zc + 0.5 - 1e-6)
        if abs(zc - base - 0.5) < 1e-6:
            base += 0.01
        quad = [(u0, y0, z0, u0, base - y0), (u1, y0, z1, u1, base - y0),
                (u1, y1, z1, u1, base - y1), (u0, y1, z0, u0, base - y1)]
        for tri in ((quad[0], quad[1], quad[2]), (quad[0], quad[2], quad[3])):
            PlanPrism._tri(mesh, tri, normal, SHADE_ART, tag + ".bevel~proj")


class Bevel(PlanPrism):
    def bevels(self):
        pl, n = self.plan, len(self.plan)
        area = sum(pl[i][0] * pl[(i + 1) % n][1] - pl[(i + 1) % n][0] * pl[i][1] for i in range(n))
        out = []
        for i in range(n):
            (xa, za), (xb, zb) = pl[i], pl[(i + 1) % n]
            L = math.hypot(xb - xa, zb - za)
            if L < 1e-6:
                continue
            nx, nz = (zb - za) / L, -(xb - xa) / L
            if (area < 0) != self.inward:
                nx, nz = -nx, -nz
            if nz > 0.02 and 0.1 < abs(nx) < 0.995:
                out.append(((xa, za), (xb, zb), (nx, 0.0, nz)))
        return out

    def emit(self, mesh):
        faces = self.bevels() if self.shrink == 1.0 else []
        if not faces:
            return PlanPrism.emit(self, mesh)
        tmp = Mesh()
        PlanPrism.emit(self, tmp)
        lines = [(zb - za, xa - xb, (zb - za) * xa + (xa - xb) * za) for (xa, za), (xb, zb), _ in faces]
        for (tri, shade, tag) in tmp.tris:
            if not any(all(abs(a * v[0] + b * v[2] - c) < 1e-4 for v in tri) for a, b, c in lines):
                mesh.tri(*tri, shade, tag)
        for p, q, normal in faces:
            bevel_face(mesh, p, q, self.y0, self.y1, normal, self.name)


class BevelFace:
    def __init__(self, name, p, q, y0, y1):
        self.name, self.y0, self.y1 = name, float(y0), float(y1)
        self.p, self.q = sorted((tuple(map(float, p)), tuple(map(float, q))))

    def emit(self, mesh):
        (xa, za), (xb, zb) = self.p, self.q
        L = math.hypot(xb - xa, zb - za)
        bevel_face(mesh, self.p, self.q, self.y0, self.y1, (-(zb - za) / L, 0.0, (xb - xa) / L), self.name)


def cut_plane(poly, a, b, c):
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]
        dp, dq = a * p[0] + b * p[2] - c, a * q[0] + b * q[2] - c
        if dp >= -1e-6:
            out.append(p)
        if (dp >= -1e-6) != (dq >= -1e-6):
            t = dp / (dp - dq)
            out.append(tuple(p[k] + (q[k] - p[k]) * t for k in range(len(p))))
    return out


class Clipped:
    def __init__(self, part, planes):
        self.part, self.planes = part, planes

    def emit(self, mesh):
        tmp = Mesh()
        if isinstance(self.part, Prism):
            emit_prism(tmp, self.part)
        else:
            self.part.emit(tmp)
        for (tri, shade, tag) in tmp.tris:
            poly = list(tri)
            for a, b, c in self.planes:
                if len(poly) >= 3:
                    poly = cut_plane(poly, a, b, c)
            if len(poly) >= 3:
                mesh.poly(poly, shade, tag)


def corner_planes(x0, x1, f, cut):
    return ((1.0, -1.0, x0 - (f - cut)), (-1.0, -1.0, -(x1 + f - cut)))


def bevel_corners(name, x0, x1, f, cut, y0, y1):
    return [BevelFace(name + "_w", (x0, f - cut), (x0 + cut, f), y0, y1),
            BevelFace(name + "_e", (x1 - cut, f), (x1, f - cut), y0, y1)]


def edge_s(x1, z, x0=0, **kw):
    from voxel_building_specs_hoenn import piece
    return piece("edge_s", [], 0, side="void", walls=[((x1, z), (x0, z))], **kw)


def plate(name, rects, side="void", lift=0.5):
    from voxel_building_specs_hoenn import piece
    pc = piece(name, [], lift, side=side)
    pc.update(plate=[tuple(r) for r in rects], alone=True)
    return pc


def cut_corners(spec, cut, height):
    walls = spec["walls"]
    f, (x0, x1) = walls["front"], walls["x"]
    inner = spec["parts"]
    planes = corner_planes(x0, x1, f, cut)
    spec["parts"] = lambda: [Clipped(p, planes) for p in inner()] + bevel_corners("corner", x0, x1, f, cut, 0, height)
    exact = []
    for r in spec["exact"]:
        if tuple(r[:4]) == (x0, r[1], x1, f):
            exact += [(x0, r[1], x1, f - cut), (x0 + cut, f - cut, x1 - cut, f)]
        else:
            exact.append(r)
    spec["exact"] = exact
    return spec


def walls_parts(w):
    x0, x1 = w["x"]
    front, back = w["front"], w["back"]
    facade_top, foot = w["rows"]
    top = w["top"]
    side = Tile(*w["side"], top=top)
    post = Tile(*w["post"], top=top) if w.get("post") else None
    return [Prism(
        "walls", x0, x1,
        [(front, 0), (front, top), (back, top), (back, 0)],
        edges={0: Proj(facade_top, foot), 2: side}, skip=(1, 3),
        caps=[Band(0, top + 1, side, front, front=post, back=post, z1=back)])]


def roof_parts(r, walls):
    shape = r["shape"]
    assert shape in ROOF_SHAPES, shape
    front, back = walls["front"], walls["back"]
    over = r.get("overhang", 2)
    if shape == "flat_angled":
        x0, x1 = r["x"]
        xa, xb = r["top_x"]
        out = [FlatAngledRoof(
            "roof", x0, x1, xa, xb, front + over, back - over, r["eave_y"], r["top_y"],
            Strip(tuple(r["top"]), repeat=r.get("course"), tail=r.get("tail"), wrap=r.get("wrap")),
            r["end_rows"])]
        low, high = walls["top"], r["eave_y"]
        if high > low:
            f, b = front + over, back - over
            rim = Tile(xa, f - high, xb, f - low, top=high)
            out.append(Prism("fascia", x0, x1, [(f, low), (f, high), (b, high), (b, low)],
                             edges={0: Proj(f - high, f - low), 2: rim}, skip=(1, 3),
                             caps=[Band(low, high + 1, rim, f)]))
        return out
    if shape == "flat":
        wall = walls["top"]
        c0, c1 = r["cornice"]
        top = wall + (c1 - c0)
        rim = Tile(*r["rim"], top=top)
        slab = [(front, wall), (front, top), (back, top), (back, wall)]
        x0, x1 = r["x"]
        pieces = r.get("pieces") or [(x0, x1, None)]
        out = []
        for i, (a, b, off) in enumerate(pieces):
            out.append(Prism(
                "roof_%d" % i, a, b, slab,
                edges={0: Proj(c0, c1), 1: Strip(tuple(r["top"]), repeat=r.get("course"), tail=r.get("tail"),
                                                  repeat_offset=off), 2: rim},
                skip=(3,), caps=[Band(wall, top + 1, rim, front)], west=a == x0, east=b == x1))
        return out
    if shape in ("hip", "gable"):
        x0, x1 = r["x"]
        args = dict(zf=front + over, zb=back - over, y0=r["eave_y"],
                    fascia=Strip(tuple(r["fascia"]), wrap=r.get("wrap")),
                    slope=Strip(tuple(r["slope"]), repeat=r.get("course"), wrap=r.get("wrap")),
                    teeth=tuple(r["teeth"]), cap=tuple(r["cap"]), pitch=r.get("pitch", 22.0),
                    ridge_u=(x0, x1), end_tile=Tile(*r["ridge_end"]), ridge_wrap=r.get("ridge_wrap"))
        if shape == "hip":
            return [HipRoof("roof", x0, x1, run=r.get("run", 6), **args)]
        from voxel_building_specs_hoenn import GableRoof
        return [GableRoof("roof", x0, x1, run=0, gable=Tile(*r["gable"]), **args)]
    raise ValueError(shape)


def unit_parts(units, roof_y):
    out = []
    for i, u in enumerate(units or ()):
        x0, x1 = u["x"]
        z, deep, high = u["front"], u["deep"], u["high"]
        side = Tile(*u["side"], top=roof_y + high)
        out.append(Prism(
            "unit_%d" % i, x0, x1,
            [(z, roof_y), (z, roof_y + high), (z - deep, roof_y + high), (z - deep, roof_y)],
            edges={2: side}, skip=(3,), caps=[Band(roof_y, roof_y + high + 1, side, z)]))
    return out


def roof_top_y(roof, walls):
    if roof["shape"] == "flat":
        return walls["top"] + roof["cornice"][1] - roof["cornice"][0]
    return roof.get("top_y", roof.get("eave_y"))


def rect_art(layout, rect):
    from PIL import Image
    from voxel_building import LayoutArt
    art = LayoutArt(layout)
    x, y, w, h = rect
    img = Image.new("RGBA", (w * 16, h * 16), (0, 0, 0, 0))
    for j in range(h):
        for i in range(w):
            img.paste(art.cell_image(art.metatile(x + i, y + j)).convert("RGBA"), (i * 16, j * 16))
    return img


def plain_rect(img, want, xs, ys, reach=None):
    px = img.load()
    a, b, c, d = want
    ww, hh = c - a, d - b
    reach = ww if reach is None else reach
    if ww < 3 or b < 0 or d > img.height:
        return want

    def column(x):
        if not 0 <= x < img.width:
            return None
        cs = [px[x, y] for y in range(b, d)]
        if any(len(q) > 3 and q[3] < 128 for q in cs):
            return None
        return tuple(sum(q[k] for q in cs) / hh for k in range(3))

    def score(u):
        cols = [column(x) for x in range(u, u + ww)]
        if None in cols:
            return None
        mid = sorted(cols, key=sum)[ww // 2]
        return sum(1 for q in cols if max(abs(q[k] - mid[k]) for k in range(3)) > 24), mid

    here = score(a)
    if here is None or here[0] == 0:
        return want
    own = {px[x, y] for y in range(b, d) for x in range(a, c)}
    best = None
    for u in range(max(xs[0], a - reach), min(xs[1], a + reach + ww) - ww + 1):
        got = score(u)
        if got is None or max(abs(got[1][k] - here[1][k]) for k in range(3)) > 16:
            continue
        if any(px[x, y] not in own for y in range(b, d) for x in range(u, u + ww)):
            continue
        if best is None or (got[0], abs(u - a)) < best[:2]:
            best = (got[0], abs(u - a), u)
    return (best[2], b, best[2] + ww, d) if best and best[0] < here[0] else want


def building(name, layout, rect, ground, walls, roof, units=None, exact=None, **extra):
    spec = dict(name=name, layout=layout, rect=rect, ground=ground, walls=walls, roof=roof, units=units or [])

    def parts():
        art = rect_art(layout, rect)
        walls["side"] = plain_rect(art, walls["side"], walls["x"], walls["rows"])
        if isinstance(roof.get("gable"), tuple):
            roof["gable"] = plain_rect(art, roof["gable"], walls["x"], walls["rows"])
        return walls_parts(walls) + roof_parts(roof, walls) + unit_parts(units, roof_top_y(roof, walls))

    spec["parts"] = parts
    spec["exact"] = exact or [(walls["x"][0], walls["rows"][0], walls["x"][1], walls["rows"][1])]
    spec.update(extra)
    return spec


def clear_floor(pc):
    return dict(pc, clear_floor=True)


def chamfered(spec, cut=6):
    walls, roof = spec["walls"], spec["roof"]
    f, (x0, x1) = walls["front"], walls["x"]
    v0 = walls["rows"][0]
    inner = spec.get("parts")

    def parts():
        side = plain_rect(rect_art(spec["layout"], spec["rect"]), walls["side"], walls["x"], walls["rows"])
        w = dict(walls, front=f - cut, side=side)
        facade = Bevel("facade", [(x0, f - cut), (x0 + cut, f), (x1 - cut, f), (x1, f - cut)], 0, walls["top"],
                       (side[0], side[2], f - 1), open_top=True)
        extra = unit_parts(spec.get("units") or [], roof_top_y(roof, walls)) if inner else []
        return walls_parts(w) + roof_parts(roof, walls) + extra + [facade]
    spec["parts"] = parts
    spec["exact"] = [(x0, v0, x1, f - cut), (x0 + cut, f - cut, x1 - cut, f)] + spec["exact"][1:]
    return spec
