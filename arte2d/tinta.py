"""Piezas de tinta de la interfaz: el logo con sangre, la pincelada de los botones y la mancha.

Uso: python3 tinta.py   (escribe en sed/arte/interfaz; en blanco para que el juego le dé el color, menos el logo)
"""
import os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
AQUI = os.path.dirname(os.path.abspath(__file__)); SAL = os.path.join(AQUI, "../sed/arte/interfaz"); FUENTE = os.path.join(AQUI, "../sed/arte/fuentes/IMFellEnglishSC.ttf")

def ruido(w, h, ex, ey, rng):
    p = Image.fromarray((rng.random((max(2, h//ey), max(2, w//ex)))*255).astype("uint8")); return np.asarray(p.resize((w, h), Image.BICUBIC)).astype(float)/255

def guardar(a, nombre):
    im = np.zeros(a.shape + (4,), "uint8"); im[..., :3] = 255; im[..., 3] = (np.clip(a, 0, 1)*255).astype("uint8"); Image.fromarray(im).save(os.path.join(SAL, nombre), optimize=True)

def suave(m, e=2):
    """m: imagen L grande; la reduce con bordes limpios."""
    return np.asarray(m.resize((m.width//e, m.height//e), Image.LANCZOS)).astype(float)/255

def gota(d, x, y, largo, r):
    d.polygon([(x-r*1.9, y-r*2), (x-r*.55, y+r*1.2), (x-r*.45, y+largo), (x+r*.45, y+largo), (x+r*.55, y+r*1.2), (x+r*1.9, y-r*2)], fill=255)
    d.ellipse([x-r, y+largo-r*1.1, x+r, y+largo+r*1.3], fill=255)

def logo():
    """S clara, E roja que gotea y D clara, con las letras gastadas de imprenta de IM Fell."""
    e = 2; w, h = 900*e, 440*e; f = ImageFont.truetype(FUENTE, 430*e); x = 10*e; rng = np.random.default_rng(3)
    im = np.zeros((h//e, w//e, 4), "uint8"); az = random.Random(5)
    seco = ruido(w//e, h//e, 9, 5, rng)*.5 + ruido(w//e, h//e, 3, 3, rng)*.5
    for c, color in (("S", (232, 230, 223)), ("e", (200, 50, 60)), ("d", (232, 230, 223))):
        m = Image.new("L", (w, h), 0); d = ImageDraw.Draw(m); d.text((x, 300*e), c, font=f, fill=255, anchor="ls")
        x0, _, x1, _ = m.getbbox(); a = np.asarray(m) > 128
        if c == "e":
            for q, la, r in ((.16, 58, 6), (.34, 24, 4), (.60, 96, 7), (.86, 40, 5)):
                px = int(x0 + (x1-x0)*q); col = np.where(a[:, px])[0]; gota(d, px, int(col[-1]) - 4*e, la*e, r*e)
        t = suave(m, e)*np.clip((.79 - seco)*9 + .5, .25, 1); v = t > 0; im[v] = np.dstack([np.full(t.shape, k, "uint8") for k in color] + [(t*255).astype("uint8")])[v]
        x = x1 + 52*e
    r = Image.fromarray(im); r.crop((0, 0, x//e, h//e)).save(os.path.join(SAL, "logo.png"), optimize=True)

def pincelada():
    rng = np.random.default_rng(11); W, H = 1000, 120; y = np.arange(H)[:, None]; x = np.arange(W)[None, :]
    borde = ruido(W, 1*4, 60, 1, rng)[0]*10 + ruido(W, 4, 9, 1, rng)[1]*4; borde2 = ruido(W, 4, 50, 1, rng)[2]*12 + ruido(W, 4, 8, 1, rng)[3]*4
    dentro = np.clip((y - 8 - borde)/1.5, 0, 1)*np.clip((H - 8 - borde2 - y)/1.5, 0, 1)
    fila = ruido(4, H, 1, 5, rng)[:, 1:2]*.5 + ruido(4, H, 1, 2, rng)[:, 2:3]*.5
    ini = np.clip((x - 6 - fila*34)/3, 0, 1); fin = np.clip((W - 8 - fila*95 - x)/9, 0, 1)
    veta = ruido(W, H, 160, 2, rng); seco = np.clip((x/W - .84)/.16, 0, 1)
    guardar(dentro*ini*fin*np.clip(1 - (veta > .60)*seco*1.3, 0, 1), "pincelada.png")

def mancha():
    az = random.Random(21); m = Image.new("L", (1024, 1024), 0); d = ImageDraw.Draw(m); import math
    pts = []
    for i in range(90):
        a = i/90*2*math.pi; r = 250 + 26*math.sin(a*3+1) + 18*math.sin(a*7) + (az.uniform(20, 170) if az.random() < .16 else az.uniform(-8, 8)); pts.append((512+r*math.cos(a), 512+r*math.sin(a)))
    d.polygon(pts, fill=255); m = m.filter(ImageFilter.GaussianBlur(9)).point(lambda v: 255 if v > 120 else 0); d = ImageDraw.Draw(m)
    for _ in range(130):
        a = az.uniform(0, 7); q = 250 + abs(az.gauss(0, 120)); r = max(1.5, az.gauss(9, 7)*(1 - (q-250)/420)); x, y = 512+q*math.cos(a), 512+q*math.sin(a); d.ellipse([x-r, y-r, x+r, y+r], fill=255)
    guardar(suave(m), "mancha.png")

logo(); pincelada(); mancha()
