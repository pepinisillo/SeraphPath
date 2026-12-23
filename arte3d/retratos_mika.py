"""Ilustraciones de Mika para la interfaz: título, retrato de los diálogos y ojos del HUD (azules y con sed).

Uso: blender -b --factory-startup -P retratos_mika.py [-- titulo|retrato|ojos|ojos_sed]
"""
import sys, os, math
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh, modelo_mika as M, animaciones_mika as A
from animaciones_mika import g, tr, capa, cintas
SAL = os.path.join(M.AQUI, "../sed/arte/interfaz")

def heroe():
    p = {"pelvis": tr(z=6), "columna": tr(z=-6), "pecho": tr(x=-3, z=-8), "cabeza": tr(x=5, z=16, y=3)}
    p["brazo.R"] = g(x=4, y=20); p["antebrazo.R"] = g(x=16, y=4); p["mano.R"] = g(x=-58, y=0, z=-34)
    p["brazo.L"] = g(x=-10, y=8); p["antebrazo.L"] = g(x=34)
    p["muslo.L"] = g(x=12, y=-7); p["pierna.L"] = g(x=-10); p["muslo.R"] = g(x=-10, y=9); p["pierna.R"] = g(x=-5); p["pie.R"] = g(x=10)
    capa(p, 20, 12, 1.0, 0)
    for k in "ICD":
        for i in range(3): p[f"capa{k}{i}"] = g(y=(20, 14, 12)[i]) @ p[f"capa{k}{i}"]
    for i in range(3): p[f"cinta{i}"] = g(x=8, y=(14, 12, 8)[i])
    p["_espada"] = True; p["vaina"] = g(x=-14); return p

def busto():
    p = A.quieto(0); p["cabeza"] = tr(x=3, z=-6); return p

# nombre: (pose, ángulo, px por metro, ancho, alto, fila de los pies, elevación, contorno)
TOMAS = {"titulo": (heroe, 28, 620, 1300, 1240, 1190, 6, .0055), "retrato": (busto, 32, 900, 620, 900, 1690, 3, .004), "ojos": (busto, 14, 2600, 640, 240, 4430, 0, .0035), "ojos_sed": (busto, 14, 2600, 640, 240, 4430, 0, .0035)}

for n in (sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else TOMAS):
    pose, ang, ppm, w, h, pies, el, li = TOMAS[n]
    if n.endswith("_sed"): M.COLORES.update(iris=("E0202E", "9C1220"), pupila=("2A0408", "2A0408"))
    arm = M.construir(); s = M.escena(ppm, w, h, pies, el); s.eevee.taa_render_samples = 32
    for o in bpy.data.objects:
        for m in o.modifiers:
            if m.type == "SOLIDIFY": m.thickness = li
        if o.type == "MESH":
            bm = bmesh.new(); bm.from_mesh(o.data); cr = bm.edges.layers.float.new("crease_edge")
            for e in bm.edges:
                if len(e.link_faces) != 2 or e.calc_face_angle() > 1.0: e[cr] = 1
            bm.to_mesh(o.data); bm.free()
            m = o.modifiers.new("suave", "SUBSURF"); m.render_levels = 1; o.modifiers.move(len(o.modifiers)-1, 1)
    A.poner(arm, pose(), ang); s.render.filepath = os.path.join(SAL, f"mika_{n}.png"); bpy.ops.render.render(write_still=True)
