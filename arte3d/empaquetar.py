"""Junta los cuadros de un personaje en una hoja y escribe su SpriteFrames para Godot.

Uso: python3 empaquetar.py CARPETA_DE_CUADROS nombre
Los cuadros se llaman <animación>_<dirección>_<n>.png, todos del mismo tamaño y con los pies en la
fila PIES. La hoja va al doble del tamaño del juego (metadato «escala» = 0,5; lo lee animador.gd).
"""
import sys, os, re, glob, importlib.util
from PIL import Image
PIES, ESCALA, ANCHO_HOJA, HUECO = 262, .5, 4096, 2
AQUI = os.path.dirname(os.path.abspath(__file__)); DEST = os.path.join(AQUI, "../sed/arte/personajes")

def main(origen, nombre):
    fps = {m[1]: (float(m[2]), m[3] == "True") for m in re.finditer(r'"(\w+)": \(\w+, \d+, (\d+), (True|False)\)', open(os.path.join(AQUI, f"animaciones_{nombre}.py")).read())}
    cu = []
    for f in glob.glob(os.path.join(origen, "*.png")):
        a, d, i = os.path.basename(f)[:-4].rsplit("_", 2); im = Image.open(f).convert("RGBA"); b = im.getbbox()
        cu.append(dict(a=a, d=d, i=int(i), im=im.crop(b), b=b, t=im.size))
    x = y = fila = 0
    for c in sorted(cu, key=lambda c: -c["im"].height):
        w, h = c["im"].size
        if x + w > ANCHO_HOJA: x, y, fila = 0, y + fila + HUECO, 0
        c["p"] = (x, y); x += w + HUECO; fila = max(fila, h)
    hoja = Image.new("RGBA", (ANCHO_HOJA, y + fila))
    for c in cu: hoja.paste(c["im"], c["p"])
    os.makedirs(DEST, exist_ok=True); hoja.save(os.path.join(DEST, nombre + ".png"), optimize=True)
    cu.sort(key=lambda c: (c["a"], c["d"], c["i"])); subs, grupos = [], {}
    for k, c in enumerate(cu):
        (px, py), (w, h), b, (W, _) = c["p"], c["im"].size, c["b"], c["t"]
        subs.append(f'[sub_resource type="AtlasTexture" id="c{k}"]\natlas = ExtResource("1")\nregion = Rect2({px}, {py}, {w}, {h})\nmargin = Rect2({b[0]}, {b[1]}, {W-w}, {2*PIES-h})\n')
        grupos.setdefault((c["a"], c["d"]), []).append(k)
    an = ",\n".join('{\n"frames": [' + ", ".join(f'{{"duration": 1.0, "texture": SubResource("c{k}")}}' for k in ks) + f'],\n"loop": {str(fps[a][1]).lower()},\n"name": &"{a}_{d}",\n"speed": {fps[a][0]}\n}}' for (a, d), ks in grupos.items())
    open(os.path.join(DEST, nombre + ".tres"), "w").write(f'[gd_resource type="SpriteFrames" format=3]\n\n[ext_resource type="Texture2D" path="res://arte/personajes/{nombre}.png" id="1"]\n\n' + "\n".join(subs) + f'\n[resource]\nanimations = [{an}]\nmetadata/escala = {ESCALA}\n')
    print(nombre, len(cu), "cuadros, hoja", hoja.size)
main(*sys.argv[1:3])
