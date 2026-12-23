"""Animaciones de Mika y render de los sprites en 8 direcciones.

Uso: blender -b --factory-startup -P animaciones_mika.py -- SALIDA [parte/partes] [animación,animación]
Cada pose es una función de t (0 a 1) que devuelve {hueso: giro}; los giros van en los ejes del
cuerpo: x > 0 hacia delante, z > 0 hacia su izquierda, y = ladearse.
"""
import sys, os, math
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, modelo_mika as M
from mathutils import Matrix, Vector as V
from math import sin, cos, pi, radians

DIRECCIONES = {"e": 90, "se": 45, "s": 0, "so": -45, "o": -90, "no": -135, "n": 180, "ne": 135}

def g(x=0, y=0, z=0):
    return Matrix.Rotation(radians(z), 3, "Z") @ Matrix.Rotation(radians(y), 3, "Y") @ Matrix.Rotation(radians(-x), 3, "X")

def tr(x=0, y=0, z=0):
    """Tronco y cabeza: x > 0 se inclina hacia delante."""
    return g(-x, y, z)

def capa(p, atras, onda=0, fase=0, abrir=0):
    for k, lado in (("I", 1), ("C", 0), ("D", -1)):
        for i in range(3):
            o = onda*sin(fase - i*1.1 + lado*.7)
            p[f"capa{k}{i}"] = g(x=-(atras*(1 if i == 0 else .45) + o), y=-lado*abrir*(1 if i == 0 else .3))

def cintas(p, x, onda=0, fase=0):
    for i in range(3): p[f"cinta{i}"] = g(x=x*(1 if i == 0 else .4) + onda*sin(fase - i))

def brazos_sueltos(p, dx=0):
    for l, s in (("L", 1), ("R", -1)):
        p["brazo."+l] = g(x=dx - 2, y=s*3); p["antebrazo."+l] = g(x=10)

def quieto(t):
    f = 2*pi*t; r = sin(f); p = {}
    p["pecho"] = tr(x=-1.2*r); p["cabeza"] = tr(x=-5 + 1.0*r)
    brazos_sueltos(p, 1.2*r)
    for l, s in (("L", 1), ("R", -1)): p["muslo."+l] = g(y=-s*2.5, x=4 if s > 0 else -4); p["pierna."+l] = g(x=-4 if s > 0 else -1); p["pie."+l] = g(y=s*2.5, x=0 if s > 0 else 5)
    capa(p, 1, 2.2, f); cintas(p, 0, 2, f)
    return p

def zancada(t, muslo=38, rodilla=82, inclina=13):
    f = 2*pi*t; p = {}
    p["pelvis"] = tr(x=inclina*.4, z=-7*cos(f)); p["columna"] = tr(x=inclina*.6, z=5*cos(f)); p["pecho"] = tr(x=inclina*.3, z=9*cos(f)); p["cabeza"] = tr(x=-inclina*.9, z=-6*cos(f))
    for l, d in (("L", 0), ("R", pi)):
        a = f + d; m = 12 + muslo*cos(a); k = 14 + rodilla*max(0, -sin(a + .25))
        p["muslo."+l] = g(x=m); p["pierna."+l] = g(x=-k); p["pie."+l] = g(x=max(-28, min(12, 8 - .5*max(0, -m))) )
    p["_salto"] = .035*abs(sin(f + .5))
    return p

def correr(t):
    f = 2*pi*t; p = zancada(t)
    for l, s, d in (("L", 1, pi), ("R", -1, 0)):
        a = f + d; p["brazo."+l] = g(x=4 + 34*cos(a), y=s*2); p["antebrazo."+l] = g(x=62 + 14*cos(a), z=-s*8)
    capa(p, 14, 7, 2*f, 2); cintas(p, 20, 7, 2*f)
    p["vaina"] = g(x=-14 + 5*sin(2*f))
    return p

def frenesi(t):
    f = 2*pi*t; p = zancada(t, 32, 70, 34); p["cabeza"] = tr(x=-26, y=5*sin(f), z=6*sin(f))
    for l, s, d in (("L", 1, pi), ("R", -1, 0)):
        a = f + d; p["brazo."+l] = g(x=88 + 14*cos(a), y=-s*8); p["antebrazo."+l] = g(x=38 + 10*sin(a)); p["mano."+l] = g(x=-20)
    capa(p, 2, 9, 2*f, 6); cintas(p, 42, 9, 2*f); p["vaina"] = g(x=-12)
    return p

def tajo(t):
    k = [(-105, 28), (-70, 20), (5, -10), (60, -30), (72, -34)]; q = t*(len(k)-1); i = min(int(q), len(k)-2); u = q-i
    z = k[i][0]*(1-u) + k[i+1][0]*u; tw = -(k[i][1]*(1-u) + k[i+1][1]*u)
    p = {"pelvis": tr(x=6, z=tw*.35), "columna": tr(x=5, z=tw*.5), "pecho": tr(x=4, z=tw*.6), "cabeza": tr(x=-8, z=-tw*1.0)}
    p["brazo.R"] = g(x=78, z=z - tw*.6); p["antebrazo.R"] = g(x=12); p["mano.R"] = g(x=-78)
    p["brazo.L"] = g(x=-28, y=14); p["antebrazo.L"] = g(x=40)
    p["muslo.L"] = g(x=38, y=-4); p["pierna.L"] = g(x=-42); p["pie.L"] = g(x=4)
    p["muslo.R"] = g(x=-24, y=6); p["pierna.R"] = g(x=-18); p["pie.R"] = g(x=16)
    capa(p, 18, 10, z/40, 8); cintas(p, 16, 8, z/40); p["vaina"] = g(x=-12); p["_espada"] = True
    return p

def impulso(t):
    p = {"pelvis": tr(x=22), "columna": tr(x=14), "pecho": tr(x=8), "cabeza": tr(x=-32)}
    p["muslo.L"] = g(x=80); p["pierna.L"] = g(x=-58); p["pie.L"] = g(x=-6)
    p["muslo.R"] = g(x=-26 - 8*t); p["pierna.R"] = g(x=-16); p["pie.R"] = g(x=-30)
    for l, s in (("L", 1), ("R", -1)): p["brazo."+l] = g(x=-34, y=s*2); p["antebrazo."+l] = g(x=20)
    capa(p, 14 + 8*t, 6, t*4, 0); cintas(p, 30, 8, t*4); p["vaina"] = g(x=-16); p["_salto"] = .03
    return p

def beber(t):
    r = sin(2*pi*t); p = {"pelvis": tr(x=16), "columna": tr(x=22 + 1.5*r), "pecho": tr(x=16 + 1.5*r), "cabeza": tr(x=10 + 2*r)}
    p["muslo.L"] = g(x=106, y=-6); p["pierna.L"] = g(x=-98); p["pie.L"] = g(x=-6)
    p["muslo.R"] = g(x=20, y=4); p["pierna.R"] = g(x=-108); p["pie.R"] = g(x=-40)
    for l, s in (("L", 1), ("R", -1)): p["brazo."+l] = g(x=84, y=-s*6); p["antebrazo."+l] = g(x=30, z=-s*16); p["mano."+l] = g(x=10)
    capa(p, -4, 2, 2*pi*t, 9); cintas(p, 50, 2, 2*pi*t); p["vaina"] = g(x=-16)
    return p

def vial(t):
    a = min(1, t*2.2); p = quieto(0); p["cabeza"] = tr(x=2 - 20*a); p["pecho"] = tr(x=-5*a)
    p["brazo.R"] = g(x=48*a, y=6*a); p["antebrazo.R"] = g(x=10 + 118*a, z=22*a); p["mano.R"] = g(x=12*a)
    capa(p, 2, 2, t*3); return p

def derribado(t):
    a = min(1, t)**1.5; p = {"_acostado": a}
    p["cabeza"] = tr(x=-6, z=28*a); p["pecho"] = tr(z=6*a)
    p["brazo.L"] = g(y=-34*a, x=6); p["antebrazo.L"] = g(x=26*a); p["brazo.R"] = g(y=26*a, x=10*a); p["antebrazo.R"] = g(x=48*a, z=20*a)
    p["muslo.L"] = g(x=34*(1 - a) + 26*a, y=-6*a); p["pierna.L"] = g(x=-50*(1-a) - 44*a); p["muslo.R"] = g(x=26*(1-a) + 4*a, y=8*a); p["pierna.R"] = g(x=-50*(1-a) - 8*a)
    p["pie.L"] = g(x=-20*a); p["pie.R"] = g(x=-24*a)
    for k, lado in (("I", 1), ("C", 0), ("D", -1)):
        for i in range(3): p[f"capa{k}{i}"] = g(x=(16 if i == 0 else 3)*a, y=-lado*(9 if i == 0 else 4)*a)
    cintas(p, -4*a); p["vaina"] = g(x=6*a, y=-10*a)
    return p

# nombre: (función, cuadros, cuadros por segundo, bucle)
ANIMACIONES = {
    "quieto": (quieto, 6, 6, True), "correr": (correr, 8, 14, True), "tajo": (tajo, 5, 42, False), "impulso": (impulso, 3, 20, False),
    "beber": (beber, 4, 4, True), "vial": (vial, 4, 8, False), "frenesi": (frenesi, 8, 14, True), "derribado": (derribado, 4, 12, False),
}

def poner(arm, p, angulo):
    esp = bpy.data.objects["espada"]; esp.hide_render = not p.get("_espada", False)
    for b in arm.pose.bones:
        r = b.bone.matrix_local.to_3x3(); m = p.get(b.name)
        b.rotation_quaternion = (r.inverted() @ m @ r).to_quaternion() if m else (1, 0, 0, 0); b.location = (0, 0, 0)
    arm.rotation_euler = (0, 0, radians(angulo)); arm.location = (0, 0, 0); a = p.get("_acostado")
    if a is not None:
        # cae de espaldas: el cuerpo gira hacia atrás y queda centrado en su sitio
        arm.matrix_world = Matrix.Rotation(radians(angulo), 4, "Z") @ Matrix.Translation((0, -.86*a, .13*a)) @ Matrix.Rotation(radians(-86*a), 4, "X")
        return
    bpy.context.view_layer.update(); bajo = 9
    for l in "LR":
        b = arm.pose.bones["pie."+l]; mm = b.matrix @ b.bone.matrix_local.inverted()
        for q in ((.1, .06, 0), (.1, -.17, .005)): bajo = min(bajo, (mm @ V((q[0]*(1 if l == "L" else -1), q[1], q[2]))).z)
        rod = arm.pose.bones["pierna."+l].head; bajo = min(bajo, rod.z - .06)
    arm.location.z = -bajo + p.get("_salto", 0)

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--")+1:]; sal = a[0]; parte, partes = map(int, a[1].split("/")) if len(a) > 1 else (0, 1)
    solo = a[2].split(",") if len(a) > 2 else list(ANIMACIONES); dirs = a[3].split(",") if len(a) > 3 else list(DIRECCIONES)
    os.makedirs(sal, exist_ok=True); arm = M.construir(); s = M.escena(); n = 0
    for nom in solo:
        fun, cu, fps, bucle = ANIMACIONES[nom]
        for i in range(cu):
            for d in dirs:
                n += 1
                if n % partes != parte: continue
                poner(arm, fun(i/cu if bucle else i/(cu-1)), DIRECCIONES[d])
                s.render.filepath = os.path.join(sal, f"{nom}_{d}_{i}.png"); bpy.ops.render.render(write_still=True)
