"""Modelo 3D de Mika para los sprites. Se construye por código y queda guardado como mika.blend.

Uso: blender -b --factory-startup -P modelo_mika.py
Medidas en metros: 1,82 de alto, mira hacia -Y. Su izquierda (la de la espada) es +X.
"""
import bpy, bmesh, math, os
from math import sin, cos, pi, radians
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

AQUI = os.path.dirname(os.path.abspath(__file__))

COLORES = {  # luz, sombra
    "blanco": ("ECE9E1", "ABA7AE"), "forro": ("B9B3AC", "8A8590"), "marino": ("34374A", "20212F"),
    "bota": ("2E2E3B", "1B1B26"), "oro": ("D9B04C", "96702F"), "crema": ("F1DDA6", "B79F72"),
    "guante": ("F6F6F8", "B4B4C2"), "piel": ("F8DECE", "D2A79C"), "pelo": ("F0CF80", "BF934E"),
    "negro": ("23232C", "131319"), "vaina": ("8E2145", "56163A"), "hoja": ("DDE3F0", "8E9AB8"),
    "ojo_blanco": ("FFFFFF", "E3E3EC"), "iris": ("3F74C4", "2C559B"), "pupila": ("14203C", "14203C"),
    "linea": ("20151A", "20151A"), "boca": ("A5655F", "A5655F"), "ceja": ("9A7436", "9A7436"),
}
NOMBRES = list(COLORES)

# ---------------- huesos
H = {}
def hueso(n, a, b, padre=None): H[n] = (V(a), V(b), padre)
hueso("raiz", (0, 0, .93), (0, 0, 1.0))
hueso("pelvis", (0, 0, .93), (0, 0, 1.05), "raiz")
hueso("columna", (0, 0, 1.05), (0, 0, 1.26), "pelvis")
hueso("pecho", (0, 0, 1.26), (0, 0, 1.50), "columna")
hueso("cuello", (0, .005, 1.50), (0, 0, 1.58), "pecho")
hueso("cabeza", (0, 0, 1.58), (0, 0, 1.82), "cuello")
for s, l in ((1, "L"), (-1, "R")):
    hueso("brazo." + l, (s*.155, .005, 1.445), (s*.228, .012, 1.185), "pecho")
    hueso("antebrazo." + l, (s*.228, .012, 1.185), (s*.268, -.005, .975), "brazo." + l)
    hueso("mano." + l, (s*.268, -.005, .975), (s*.285, -.012, .80), "antebrazo." + l)
    hueso("muslo." + l, (s*.082, 0, .92), (s*.090, -.006, .53), "pelvis")
    hueso("pierna." + l, (s*.090, -.006, .53), (s*.096, .012, .10), "muslo." + l)
    hueso("pie." + l, (s*.096, .012, .10), (s*.108, -.15, .02), "pierna." + l)
CAPA = {"I": (.25, .07), "C": (0, .16), "D": (-.25, .07)}
CAPA_Z = [1.36, 1.05, .72, .36]
def capa_xy(k, z):
    t = (1.36 - z)
    x, y = CAPA[k]
    return x*(1 + .35*t), y + .16*t
for k in CAPA:
    for i in range(3):
        a, b = CAPA_Z[i], CAPA_Z[i+1]
        hueso(f"capa{k}{i}", (*capa_xy(k, a), a), (*capa_xy(k, b), b), "pecho" if i == 0 else f"capa{k}{i-1}")
for i, (a, b) in enumerate(((1.44, 1.2), (1.2, .95), (.95, .69))):
    hueso(f"cinta{i}", (0, -.145, a), (0, -.15, b), "pecho" if i == 0 else f"cinta{i-1}")
hueso("vaina", (.165, .02, 1.05), (.205, .10, .27), "pelvis")

# ---------------- malla
Vs, Fs, Ms, Ps = [], [], [], []   # vértices, caras, material, pesos por vértice

def dist_seg(p, a, b):
    d = b - a; t = max(0, min(1, (p-a).dot(d)/d.length_squared)); return (p - a - d*t).length

def pesos_auto(huesos, pot=5):
    def f(p):
        w = [(h, 1/(dist_seg(p, *H[h][:2]) + .004)**pot) for h in huesos]
        s = sum(x for _, x in w); return {h: x/s for h, x in w if x/s > .02}
    return f

def cadena(huesos):
    """Pesos a lo largo de una cadena recta: mezcla solo cerca de las articulaciones."""
    def f(p):
        z = p.z; r = {}
        for i, h in enumerate(huesos):
            a, b = H[h][0].z, H[h][1].z
            m = .045
            arriba = 1 if i == 0 else max(0, min(1, (a + m - z)/(2*m)))
            abajo = 1 if i == len(huesos)-1 else max(0, min(1, (z - b + m)/(2*m)))
            r[h] = arriba*abajo
        s = sum(r.values()) or 1
        return {h: x/s for h, x in r.items() if x > .01}
    return f

def meter(verts, caras, mat, pesos):
    """mat: nombre o función(centro)->nombre; pesos: hueso, dict o función(p)->dict."""
    bm = bmesh.new(); vs = [bm.verts.new(v) for v in verts]
    for c in caras:
        try: bm.faces.new([vs[i] for i in c])
        except ValueError: pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.verts.index_update()
    base = len(Vs)
    for v in bm.verts:
        Vs.append(v.co.copy())
        Ps.append({pesos: 1.0} if isinstance(pesos, str) else pesos if isinstance(pesos, dict) else pesos(v.co))
    for f in bm.faces:
        Fs.append([base + v.index for v in f.verts])
        Ms.append(mat if isinstance(mat, str) else mat(f.calc_center_median()))
    bm.free()

def anillos(rs, mat, pesos, tapas=True, bucle=False):
    n = len(rs[0]); vs = [p for r in rs for p in r]; cs = []
    m = len(rs)
    for i in range(m if bucle else m-1):
        for j in range(n):
            a, b = i*n + j, i*n + (j+1) % n; c, d = ((i+1) % m)*n + (j+1) % n, ((i+1) % m)*n + j
            cs.append((a, b, c, d))
    if tapas and not bucle:
        cs += [tuple(range(n)), tuple(range((m-1)*n, m*n))]
    meter(vs, cs, mat, pesos)
    return vs, cs

def elipse(c, rx, ry, n=20, exp=2.0):
    r = []
    for j in range(n):
        a = 2*pi*j/n; x, y = cos(a), sin(a)
        k = (abs(x)**exp + abs(y)**exp)**(-1/exp)
        r.append(V((c[0] + rx*x*k, c[1] + ry*y*k, c[2])))
    return r

def torno(secs, mat, pesos, n=20, exp=2.0, **k):
    """secs: (z, rx, ry, y, x)"""
    return anillos([elipse((s[4] if len(s) > 4 else 0, s[3] if len(s) > 3 else 0, s[0]), s[1], s[2], n, exp) for s in secs], mat, pesos, **k)

def suave(pts, n):
    pts = [V(p) for p in pts]; P = [pts[0]*2 - pts[1]] + pts + [pts[-1]*2 - pts[-2]]; r = []
    for i in range(n):
        t = i/(n-1)*(len(pts)-1); k = min(int(t), len(pts)-2); u = t - k
        a, b, c, d = P[k:k+4]
        r.append(.5*((2*b) + (c-a)*u + (2*a-5*b+4*c-d)*u*u + (3*b-a-3*c+d)*u**3))
    return r

def tira(pts, ancho, grueso, mat, pesos, n=9, lados=8, normal=None, exp=2.0):
    """Tubo aplanado por una curva. ancho y grueso: número o función(t). normal: función(p)->dirección del grueso."""
    c = suave(pts, n); rs = []
    for i, p in enumerate(c):
        t = i/(n-1); d = (c[min(i+1, n-1)] - c[max(i-1, 0)]).normalized()
        nn = normal(p) if normal else V((0, -1, 0)) if abs(d.y) < .9 else V((0, 0, 1))
        s = d.cross(nn).normalized(); nn = s.cross(d).normalized()
        w = ancho(t) if callable(ancho) else ancho; g = grueso(t) if callable(grueso) else grueso
        r = []
        for j in range(lados):
            a = 2*pi*(j+.5)/lados; x, y = cos(a), sin(a); k = (abs(x)**exp + abs(y)**exp)**(-1/exp)
            r.append(p + s*w*x*k + nn*g*y*k)
        rs.append(r)
    anillos(rs, mat, pesos)

def bola(c, r, mat, pesos, n=8):
    r = V(r) if hasattr(r, "__len__") else V((r, r, r)); c = V(c)
    rs = [[c + V((r.x*sin(pi*i/n)*cos(2*pi*j/n), r.y*sin(pi*i/n)*sin(2*pi*j/n), r.z*cos(pi*i/n))) for j in range(n)] for i in range(1, n)]
    vs = [c + V((0, 0, r.z))] + [p for q in rs for p in q] + [c - V((0, 0, r.z))]; cs = []
    for j in range(n):
        cs.append((0, 1+j, 1+(j+1) % n)); u = 1 + (n-2)*n; cs.append((len(vs)-1, u+j, u+(j+1) % n))
        for i in range(n-2): cs.append((1+i*n+j, 1+i*n+(j+1) % n, 1+(i+1)*n+(j+1) % n, 1+(i+1)*n+j))
    meter(vs, cs, mat, pesos)

def placa(contorno, grueso, mat, pesos):
    """Contorno de puntos 3D extruido hacia atrás (+Y)."""
    a = [V(p) for p in contorno]; b = [p + V((0, grueso, 0)) for p in a]; n = len(a)
    meter(a + b, [tuple(range(n)), tuple(range(n, 2*n))] + [(i, (i+1) % n, n+(i+1) % n, n+i) for i in range(n)], mat, pesos)

def aro(c, R, r, mat, pesos, eje="y", n=14):
    rs = []
    for i in range(n):
        a = 2*pi*i/n
        e = V((cos(a), 0, sin(a))) if eje == "y" else V((cos(a), sin(a), 0)); u = V((0, 1, 0)) if eje == "y" else V((0, 0, 1))
        rs.append([V(c) + e*(R + r*cos(b)) + u*r*sin(b) for b in (2*pi*j/6 for j in range(6))])
    anillos(rs, mat, pesos, bucle=True)

def rayo(malla):
    t = BVHTree.FromPolygons(*malla)
    def y(x, z, sep=.003):
        p = t.ray_cast(V((x, -1, z)), V((0, 1, 0)))[0]
        return (p.y if p else -.08) - sep
    return y

TRONCO = cadena(["pelvis", "columna", "pecho"])
# --- torso, falda y cinturón
torso = torno([(1.09, .120, .086), (1.15, .116, .084), (1.25, .128, .094), (1.35, .143, .102), (1.42, .150, .100), (1.465, .125, .085), (1.50, .070, .062), (1.515, .045, .05)], "blanco", TRONCO, n=24, exp=2.3)
yt = rayo(torso)
def falda_mat(c):
    a = math.degrees(math.atan2(-c.y, c.x))
    return "marino" if c.z < 1.07 and (57 < a < 73 or 107 < a < 123) else "blanco"
def falda_pesos(p):
    w = max(0, min(.55, (1.10 - p.z)/.18*.55)); s = max(0, min(1, p.x/.10*.5 + .5))
    return {"pelvis": 1-w, "muslo.L": w*s, "muslo.R": w*(1-s)}
falda = torno([(1.135, .122, .090), (1.08, .134, .100), (1.0, .150, .114), (.925, .166, .126), (.93, .150, .11), (1.05, .11, .08)], falda_mat, falda_pesos, n=36, exp=2.3)
yf = rayo(falda)
torno([(1.128, .124, .092), (1.13, .131, .099), (1.17, .127, .096), (1.172, .115, .088)], "marino", "pelvis", n=24, exp=2.3)
placa([(.045, -.106, 1.127), (.062, -.106, 1.127), (.062, -.106, 1.173), (.045, -.106, 1.173)], .01, "oro", "pelvis")
for x in (-.095, .095, -.02):
    placa([(x-.006, yt(x, 1.15)-.024, 1.122), (x+.006, yt(x, 1.15)-.024, 1.122), (x+.006, yt(x, 1.15)-.024, 1.178), (x-.006, yt(x, 1.15)-.024, 1.178)], .012, "blanco" if x != -.02 else "oro", "pelvis")
# correas cruzadas de la falda
for s in (1, -1):
    for z, z2 in ((1.095, .995), (.995, 1.095)):
        c = [(s*.085, z), (s*.128, z+.018), (s*.128, z-.014), (s*.095, z-.02)]
        placa([(x, yf(x, q, .008), q) for x, q in c], .012, "marino", falda_pesos)
        tira([(s*.09, yf(s*.09, z, .008), z), (s*.045, yf(s*.045, (z*3+z2)/4, .010), (z*3+z2)/4), (0, yf(0, 1.045, .012), 1.045)], .0045, .004, "marino", falda_pesos, n=6, lados=6)
# botones
for x in (.066, -.066):
    for z in (1.345, 1.27, 1.198, 1.105):
        f, h = (yt, "pecho" if z > 1.26 else "columna") if z > 1.12 else (yf, "pelvis")
        bola((x, f(x, z, .002), z), (.0105, .006, .0105), "oro", h)
    tira([(x*.80, yt(x*.8, 1.44), 1.44), (x*.80, yt(x*.8, 1.3), 1.3), (x*.80, yt(x*.8, 1.18), 1.18)], .0016, .002, "forro", TRONCO, n=7, lados=4)
# cuello del uniforme
torno([(1.485, .068, .064, .004), (1.53, .060, .058, .004), (1.572, .062, .060, .004), (1.572, .052, .050, .004), (1.50, .05, .05, .004)], "marino", "cuello", n=18)
aro((0, .004, 1.560), .061, .0032, "oro", "cuello", "z", 18)
torno([(1.50, .040, .042, .008), (1.62, .038, .042, .010)], "piel", "cuello", n=12)

# --- piernas y botas
torno([(1.02, .105, .078), (.93, .120, .088), (.86, .112, .080), (.835, .05, .05)], "blanco", {"pelvis": 1}, n=20)
for s, l in ((1, "L"), (-1, "R")):
    P = cadena([f"muslo.{l}", f"pierna.{l}"])
    def yp(z): return -.006*(1-abs(z-.53)/.42) + (.012 if z < .3 else 0)
    def xp(z): return s*(.082 + (.92-z)*.018)
    torno([(z, r, r*1.06, yp(z), xp(z)) for z, r in ((.95, .070), (.90, .077), (.82, .073), (.76, .06))], "blanco", P, n=16)
    torno([(z, r, r*1.08, yp(z), xp(z)) for z, r in ((.80, .070), (.838, .083), (.842, .084), (.825, .082), (.74, .074), (.64, .066), (.56, .060), (.51, .057), (.44, .058), (.37, .059), (.28, .052), (.18, .042), (.12, .041), (.07, .044), (.03, .04))], "bota", P, n=16)
    aro((xp(.835), yp(.835), .836), .083, .004, "marino", P, "z", 16)
    # pie: secciones a lo largo de -Y
    fx = xp(.05); rs = []
    for y, w, h, z0 in ((.062, .026, .030, .035), (.045, .038, .05, .045), (0, .041, .052, .047), (-.06, .042, .040, .038), (-.12, .046, .032, .031), (-.165, .040, .026, .026), (-.19, .022, .016, .019)):
        q = -y/.19*.012*s
        rs.append([V((fx + q + w*cos(a), y, max(.004, z0 + h*sin(a)))) for a in (2*pi*j/12 for j in range(12))])
    anillos(rs, "bota", f"pie.{l}")
    placa([(fx - .038, .062-.002, 0), (fx + .038, .062-.002, 0), (fx + .038, .062-.002, .028), (fx-.038, .062-.002, .028)], -.055, "negro", f"pie.{l}")
    for z in (.80, .755, .71, .30, .262, .225):
        r = .080 if z > .75 else .074 if z > .6 else .054
        bola((xp(z) + s*r, yp(z), z), (.006, .010, .010), "oro", P)

# --- brazos
for s, l in ((1, "L"), (-1, "R")):
    A, B, C = H[f"brazo.{l}"][0], H[f"brazo.{l}"][1], H[f"antebrazo.{l}"][1]
    def en(z):
        a, b = (A, B) if z > B.z else (B, C); return a.lerp(b, (a.z - z)/(a.z - b.z))
    P = cadena([f"brazo.{l}", f"antebrazo.{l}"])
    def secc(z, r, ry=None): q = en(z); return (z, r, ry or r, q.y, q.x)
    torno([secc(1.485, .030), secc(1.47, .048), secc(1.43, .058), secc(1.33, .053), secc(1.22, .047), secc(1.15, .046), secc(1.09, .043)], "blanco", P, n=14)
    F = f"antebrazo.{l}"
    torno([secc(1.13, .045), secc(1.157, .064, .066), secc(1.15, .066, .068), secc(1.03, .060, .062), secc(.995, .057, .059), secc(.985, .045, .046)], "marino", F, n=16)
    for z in (1.128, 1.108):
        q = en(z); aro(q, .0655, .0045, "crema", F, "z", 16)
    for z in (1.08, 1.05, 1.02):
        q = en(z); bola((q.x + s*.062, q.y, z), (.006, .009, .009), "oro", F)
    M = f"mano.{l}"
    torno([(1.0, .030, .032, C.y, C.x), (.965, .028, .034, C.y, C.x), (.93, .026, .044, C.y-.002, C.x+s*.004), (.895, .024, .046, C.y-.004, C.x+s*.006), (.875, .018, .040, C.y-.004, C.x+s*.007)], "guante", M, n=12)
    for i, (dy, la) in enumerate(((-.034, .062), (-.012, .074), (.011, .070), (.032, .054))):
        x0 = C.x + s*.006
        tira([(x0, C.y+dy, .888), (x0 + s*.004, C.y+dy*1.05, .888-la*.5), (x0 - s*.006, C.y+dy*1.05, .888-la)], lambda t: .0115-.003*t, .0105, "guante", M, n=5, lados=6)
    tira([(C.x-s*.004, C.y-.030, .935), (C.x-s*.012, C.y-.055, .905), (C.x-s*.014, C.y-.060, .868)], lambda t: .013-.004*t, .012, "guante", M, n=5, lados=6)

# --- armadura del hombro izquierdo (sobre la capa)
for i, z in enumerate((1.425, 1.392, 1.359, 1.326)):
    q = H["brazo.L"][0].lerp(H["brazo.L"][1], (1.445-z)/.26)
    bola((q.x + .066 + (1.425-z)*.25, q.y + .030, z), (.050, .080, .024), "negro", "brazo.L", 12)
for z, r, h in ((1.275, .046, .045), (1.205, .042, .07)):
    q = H["brazo.L"][0].lerp(H["brazo.L"][1], (1.445-z)/.26)
    n = 8; arriba, abajo = [], []
    rs = []
    for k, (dz, e) in enumerate(((.03, .8), (.0, 1.0), (-.03, .8), (-h, .08))):
        rs.append([V((q.x + .098 + .014*cos(a), q.y + .035 + r*1.25*e*sin(a), z + dz)) for a in (2*pi*j/8 for j in range(8))])
    anillos(rs, "negro", "brazo.L")

# --- capa
def capa_pesos(p):
    w = pesos_auto([f"capa{k}{i}" for k in CAPA for i in range(3)], 4)(p)
    t = max(0, min(1, (p.z - 1.24)/.14))   # arriba manda el pecho
    lado = max(0, min(1, (abs(p.x) - .14)/.10)) * max(0, 1 - max(0, 1.33 - p.z)/.22) * .55
    r = {h: x*(1-t)*(1-lado) for h, x in w.items()}
    r["pecho"] = t*(1-lado); r["brazo.L" if p.x > 0 else "brazo.R"] = lado
    return r
NIVEL = [  # z atrás, z adelante, rx, ry, y, ángulo hasta el borde (0 = espalda)
    (1.515, 1.490, .085, .080, .005, 172), (1.490, 1.462, .150, .112, .008, 172), (1.45, 1.415, .218, .132, .010, 160),
    (1.38, 1.34, .262, .140, .014, 138), (1.29, 1.24, .286, .150, .024, 116), (1.18, 1.14, .300, .168, .036, 100),
    (1.02, 1.00, .312, .200, .052, 92), (.84, .83, .330, .238, .070, 88), (.65, .65, .352, .276, .088, 86), (.46, .48, .374, .312, .104, 85), (.335, .385, .388, .332, .112, 84)]
nu = 61
def capa_malla(sep):
    r = []
    for i, (za, zd, rx, ry, y0, fi) in enumerate(NIVEL):
        v = i/(len(NIVEL)-1); f = max(0, v-.25)/.75
        for j in range(nu):
            u = j/(nu-1)*2-1; a = radians(fi)*u
            k = 1 + f*(.10*cos(a*7.0) + .035*cos(a*13.0 + 1)) - sep/.3
            z = za + (zd - za)*abs(u)**2 + f*.02*cos(a*7.0)
            r.append(V((rx*k*sin(a), y0 + ry*k*cos(a), z)))
    return r
fuera, dentro = capa_malla(0), capa_malla(.009); N = len(fuera); m = len(NIVEL); cs = []
for i in range(m-1):
    for j in range(nu-1):
        c = (i*nu+j, i*nu+j+1, (i+1)*nu+j+1, (i+1)*nu+j); cs.append(c); cs.append(tuple(N+q for q in reversed(c)))
borde = [j for j in range(nu)] + [i*nu+nu-1 for i in range(1, m)] + [(m-1)*nu+j for j in range(nu-2, -1, -1)] + [i*nu for i in range(m-2, 0, -1)]
cs += [(borde[i], borde[(i+1) % len(borde)], N+borde[(i+1) % len(borde)], N+borde[i]) for i in range(len(borde))]
_dentro = BVHTree.FromPolygons(dentro, [c for c in cs if min(c) >= N] and [tuple(q-N for q in c) for c in cs if min(c) >= N])
meter(fuera + dentro, cs, lambda c: "forro" if _dentro.find_nearest(c)[3] < .0012 else "blanco", capa_pesos)
# capucha caída alrededor del cuello
rs = []
for i in range(24):
    a = 2*pi*i/24; at = (1+cos(a))/2            # 1 = espalda
    R = .118 + .012*at; c = V((R*1.22*sin(a), .008 + (R*.86 + .035*at**2)*cos(a), 1.492 - .010*at))
    ex = V((sin(a), cos(a), 0)); g = .032 + .024*at**1.5; h = .030 + .040*at**2
    rs.append([c + ex*g*cos(b) + V((0, 0, 1))*(h*sin(b)) - V((0, 0, .03*at**2)) for b in (2*pi*j/10 for j in range(10))])
anillos(rs, "blanco", "pecho", bucle=True)
tira([(-.10, .150, 1.50), (0, .205, 1.40), (.10, .150, 1.50)], .040, .030, "blanco", "pecho", n=9, lados=10, normal=lambda p: V((0, 1, .35)).normalized())
# nudo, cintas y broche en forma de llave
bola((-.030, -.138, 1.445), (.044, .028, .030), "blanco", "pecho", 10)
bola((-.052, -.142, 1.420), (.026, .020, .032), "blanco", "pecho", 8)
CINTA = cadena(["cinta0", "cinta1", "cinta2"])
for x0, x1, z1 in ((-.018, -.036, .70), (.016, .042, .75)):
    tira([(x0, -.140, 1.43), (x0*1.2, -.148, 1.20), (x1*.8, -.158, .97), (x1, -.165, z1)], lambda t: .0145 + .002*t, .0035, "blanco", CINTA, n=13, lados=6, normal=lambda p: V((0, -1, 0)), exp=4)
bola((.006, -.165, 1.452), (.026, .012, .028), "oro", "pecho", 10)
aro((0, -.150, 1.512), .019, .006, "oro", "pecho")
tira([(.02, -.166, 1.452), (.09, -.160, 1.440), (.142, -.146, 1.434)], .0085, .007, "oro", "pecho", n=6, lados=6)
aro((.162, -.138, 1.436), .021, .0065, "oro", "pecho")
for x in (.088, .116):
    tira([(x, -.158, 1.438), (x, -.160, 1.412), (x, -.160, 1.385)], .005, .005, "oro", "pecho", n=4, lados=6)

# --- vaina
def vm(c): return "oro" if c.z > 1.03 or c.z < .37 else "vaina"
tira([(.165, .02, 1.07), (.180, .055, .75), (.205, .10, .26)], lambda t: .017 if t < .93 else .012, .012, vm, "vaina", n=22, lados=8, normal=lambda p: V((1, 0, 0)))
tira([(.163, .012, 1.07), (.158, 0, 1.13), (.152, -.018, 1.19)], .011, .011, "negro", "vaina", n=5, lados=8, normal=lambda p: V((1, 0, 0)))

# --- cabeza
CZ = "cabeza"
cabeza = torno([(1.553, .012, .014, -.052), (1.566, .030, .032, -.045), (1.590, .049, .054, -.030), (1.625, .067, .078, -.012), (1.665, .077, .091, -.002), (1.705, .081, .096, .003), (1.745, .079, .094, .006), (1.78, .064, .076, .008), (1.803, .034, .04, .008)], "piel", CZ, n=28)
yc = rayo(cabeza)
bola((0, yc(0, 1.634, -.004), 1.634), (.006, .011, .009), "piel", CZ, 6)
def parche(cx, cz, w, h, mat, sep, n=14, corte=None, giro=0):
    c = []
    for j in range(n):
        a = 2*pi*j/n; x, z = w*cos(a), h*sin(a)
        if corte is not None: z = min(z, corte - giro*x)
        c.append((cx + x, cz + z))
    placa([(x, yc(x, z, sep), z) for x, z in c], .0015, mat, CZ)
for s in (1, -1):
    ex, ez = s*.037, 1.664
    parche(ex, ez, .0185, .0125, "ojo_blanco", .0012, corte=.008)
    parche(ex, ez-.0005, .0095, .0120, "iris", .0024, corte=.008)
    parche(ex, ez+.001, .0045, .0065, "pupila", .0034)
    parche(ex + .003, ez+.004, .0022, .0026, "ojo_blanco", .0044, 6)
    pts = [(ex - s*.019, ez+.004), (ex, ez+.0115), (ex + s*.022, ez+.006)]
    tira([(x, yc(x, z, .004), z) for x, z in pts], lambda t: .0024+.0018*t, .002, "linea", CZ, n=7, lados=6)
    pts = [(ex - s*.018, ez+.021), (ex, ez+.027), (ex + s*.024, ez+.028)]
    tira([(x, yc(x, z, .003), z) for x, z in pts], .0018, .0015, "ceja", CZ, n=5, lados=5)
    # oreja
    bola((s*.082, .010, 1.655), (.010, .018, .026), "piel", CZ, 8)
tira([(x, yc(x, 1.594, .002), 1.594 - abs(x)*.05) for x in (-.013, 0, .013)], .0013, .0012, "boca", CZ, n=5, lados=4)

# --- pelo
CC = V((0, .012, 1.705))
fuera_pelo = lambda p: (p - CC).normalized()
torno([(1.60, .062, .040, .050), (1.63, .080, .062, .042), (1.68, .092, .080, .030), (1.735, .095, .092, .020)], "pelo", CZ, n=24)
torno([(1.72, .094, .090, .021), (1.745, .096, .104, .010), (1.785, .084, .096, .010), (1.813, .055, .064, .010), (1.825, .02, .024, .010)], "pelo", CZ, n=24)
def mechon(pts, w, g=None, n=9, punta=.10):
    f = lambda t: w*((.62 + .38*sin(min(1, t/.45)*pi/2)) if t < .45 else max(punta, 1 - ((t-.45)/.55)**1.7))
    tira(pts, f, lambda t: (g or w*.42)*max(.18, f(t)/w), "pelo", CZ, n=n, lados=8, normal=fuera_pelo)
# flequillo (x arriba, x abajo, z de la punta, ancho)
for xa, xb, z, w in ((-.052, -.074, 1.668, .021), (-.032, -.054, 1.690, .019), (-.014, -.024, 1.694, .018), (.002, .004, 1.648, .016), (.018, .030, 1.692, .018), (.034, .052, 1.686, .019), (.052, .075, 1.672, .021)):
    f = 1 - (xb/.13)**2
    mechon([(xa*.45, -.030, 1.822), (xa, -.093*f, 1.778), (xb*.98, -.112*f, 1.722), (xb, -.113*f, z)], w)
for s in (1, -1):
    # patillas y costados
    mechon([(s*.040, -.030, 1.815), (s*.088, -.062, 1.750), (s*.096, -.070, 1.660), (s*.078, -.078, 1.572)], .022)
    mechon([(s*.045, -.005, 1.818), (s*.100, -.030, 1.745), (s*.108, -.036, 1.650), (s*.096, -.045, 1.560)], .026)
    mechon([(s*.040, .010, 1.820), (s*.106, .005, 1.745), (s*.112, .010, 1.650), (s*.118, .000, 1.575)], .028)
    mechon([(s*.040, .030, 1.820), (s*.102, .045, 1.745), (s*.108, .055, 1.660), (s*.128, .060, 1.590)], .029)
    mechon([(s*.030, .050, 1.815), (s*.084, .085, 1.745), (s*.092, .100, 1.655), (s*.106, .112, 1.580)], .029)
    mechon([(s*.015, .060, 1.815), (s*.050, .112, 1.745), (s*.055, .122, 1.650), (s*.060, .140, 1.572)], .030)
    # puntas que se levantan
    mechon([(s*.085, .02, 1.76), (s*.112, .03, 1.715), (s*.142, .025, 1.690)], .020)
    mechon([(s*.070, .075, 1.77), (s*.098, .108, 1.725), (s*.118, .138, 1.712)], .021)
mechon([(0, .060, 1.818), (0, .120, 1.745), (.004, .128, 1.650), (-.006, .142, 1.565)], .032)
mechon([(.01, .075, 1.80), (-.012, .135, 1.755), (-.03, .165, 1.738)], .022)
mechon([(-.010, .010, 1.808), (-.030, .006, 1.845), (-.012, .000, 1.872), (.030, -.012, 1.868), (.062, -.022, 1.848)], .012, .006, n=13)
mechon([(-.004, -.008, 1.816), (.024, -.018, 1.836), (.060, -.026, 1.828), (.095, -.030, 1.820)], .015, .008, n=9)

# ---------------- objetos de Blender
def limpiar():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def lineal(h):
    f = lambda c: c/12.92 if c <= .04045 else ((c+.055)/1.055)**2.4
    return tuple(f(int(h[i:i+2], 16)/255) for i in (0, 2, 4)) + (1,)

def material(n):
    m = bpy.data.materials.new(n); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    N = t.nodes.new; o = N("ShaderNodeOutputMaterial"); e = N("ShaderNodeEmission"); d = N("ShaderNodeBsdfDiffuse"); r = N("ShaderNodeShaderToRGB"); c = N("ShaderNodeValToRGB")
    d.inputs[0].default_value = (1, 1, 1, 1); c.color_ramp.interpolation = "CONSTANT"
    c.color_ramp.elements[0].color = lineal(COLORES[n][1]); c.color_ramp.elements[1].color = lineal(COLORES[n][0]); c.color_ramp.elements[1].position = {"piel": .12, "blanco": .42, "bota": .5}.get(n, .34)
    t.links.new(d.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], c.inputs[0]); t.links.new(c.outputs[0], e.inputs[0]); t.links.new(e.outputs[0], o.inputs[0])
    return m

def contorno():
    m = bpy.data.materials.new("contorno"); m.use_nodes = True; t = m.node_tree; t.nodes.clear()
    o = t.nodes.new("ShaderNodeOutputMaterial"); e = t.nodes.new("ShaderNodeEmission"); e.inputs[0].default_value = lineal("15131C"); t.links.new(e.outputs[0], o.inputs[0])
    m.use_backface_culling = True
    return m

SIN_LINEA = {"ojo_blanco", "iris", "pupila", "linea", "boca", "ceja"}

def objeto(nombre, vs, fs, ms, ps, arm, linea=.0055):
    me = bpy.data.meshes.new(nombre); me.from_pydata(vs, [], fs); ob = bpy.data.objects.new(nombre, me); bpy.context.collection.objects.link(ob)
    for n in NOMBRES: me.materials.append(bpy.data.materials.get(n) or material(n))
    for _ in NOMBRES: me.materials.append(bpy.data.materials.get("contorno") or contorno())
    for p, m in zip(me.polygons, ms): p.material_index = NOMBRES.index(m); p.use_smooth = True
    g = {}
    for i, w in enumerate(ps):
        for h, x in w.items():
            if x > .005: (g.get(h) or g.setdefault(h, ob.vertex_groups.new(name=h))).add([i], x, "REPLACE")
    gl = ob.vertex_groups.new(name="linea"); sin = {i for f, m in zip(fs, ms) if m in SIN_LINEA for i in f}
    gl.add([i for i in range(len(vs)) if i not in sin], 1, "REPLACE")
    a = ob.modifiers.new("esqueleto", "ARMATURE"); a.object = arm; ob.parent = arm
    s = ob.modifiers.new("contorno", "SOLIDIFY"); s.thickness = linea; s.offset = 1; s.use_flip_normals = True; s.use_rim = False; s.material_offset = len(NOMBRES); s.vertex_group = "linea"
    return ob

def construir():
    limpiar()
    ad = bpy.data.armatures.new("esqueleto"); arm = bpy.data.objects.new("Mika", ad); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
    for n, (a, b, p) in H.items():
        e = ad.edit_bones.new(n); e.head, e.tail = a, b; e.roll = 0
        if p: e.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in arm.pose.bones: b.rotation_mode = "QUATERNION"
    objeto("cuerpo", Vs, Fs, Ms, Ps, arm)
    # espada desenvainada, en la mano derecha (solo se ve al atacar)
    global_ = (Vs[:], Fs[:], Ms[:], Ps[:])
    for q in (Vs, Fs, Ms, Ps): q.clear()
    c = H["mano.R"][0].lerp(H["mano.R"][1], .55); M = "mano.R"
    tira([c + V((0, .09, 0)), c, c + V((0, -.06, 0))], .011, .011, "negro", M, n=4, lados=8, normal=lambda p: V((1, 0, 0)))
    tira([c + V((0, -.055, 0)), c + V((0, -.075, 0))], .030, .012, "oro", M, n=3, lados=8, normal=lambda p: V((1, 0, 0)))
    tira([c + V((0, -.07, 0)), c + V((0, -.45, .008)), c + V((0, -.86, .035))], lambda t: .015*(1 if t < .85 else max(.08, (1-t)/.15)), .005, "hoja", M, n=14, lados=6, normal=lambda p: V((1, 0, 0)))
    objeto("espada", Vs, Fs, Ms, Ps, arm)
    for q, g in zip((Vs, Fs, Ms, Ps), global_): q[:] = g
    return arm

def escena(px_por_m=150, ancho=384, alto=350, pies=262, elevacion=30):
    """Cámara ortográfica del juego (2:1 = 30°), con los pies en la fila `pies` de la imagen."""
    s = bpy.context.scene; s.render.engine = "BLENDER_EEVEE"; s.eevee.taa_render_samples = 16; s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"; s.render.resolution_x, s.render.resolution_y = ancho, alto; s.render.resolution_percentage = 100
    s.render.image_settings.file_format = "PNG"; s.render.image_settings.color_mode = "RGBA"
    s.world = bpy.data.worlds.new("mundo"); s.world.use_nodes = True; s.world.node_tree.nodes["Background"].inputs[0].default_value = (0, 0, 0, 1)
    cd = bpy.data.cameras.new("camara"); cam = bpy.data.objects.new("camara", cd); bpy.context.collection.objects.link(cam); s.camera = cam
    cd.type = "ORTHO"; cd.ortho_scale = max(ancho, alto)/px_por_m; e = radians(elevacion)
    cam.rotation_euler = (pi/2 - e, 0, 0); arriba = V((0, sin(e), cos(e))); cam.location = V((0, -cos(e), sin(e)))*8 + arriba*((pies - alto/2)/px_por_m)
    ld = bpy.data.lights.new("sol", "SUN"); ld.energy = 3; ld.use_shadow = False; l = bpy.data.objects.new("sol", ld); bpy.context.collection.objects.link(l)
    l.rotation_euler = V((-.55, -.62, 1.0)).to_track_quat("Z", "Y").to_euler()
    return s

if __name__ == "__main__":
    construir(); escena(); bpy.ops.wm.save_as_mainfile(filepath=os.path.join(AQUI, "mika.blend")); print("caras", len(Fs))
