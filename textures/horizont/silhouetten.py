# Aufruf aus dem Projektordner: python3 textures/horizont/silhouetten.py
# Zeichnet Silhouetten für den Horizont: Waldsaum (3 Varianten + niedrig), Dorf mit Kirche, Hügel, Rauchwölkchen.
# Schreibt PNGs nach textures/horizont und die Schornstein-Positionen (Anteil von Breite/Höhe) als JSON.
import json, math, random
from PIL import Image, ImageDraw, ImageFilter
OUT = 'textures/horizont/'
random.seed(7)

def grad(w, h, top, bottom):
    img = Image.new('RGBA', (w, h))
    px = img.load()
    for y in range(h):
        t = y / (h - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
        for x in range(w): px[x, y] = c
    return img

def compose(shape_mask, colors):
    w, h = shape_mask.size
    img = grad(w, h, *colors)
    img.putalpha(shape_mask)
    return img

def forest(name, w, h, base, tmin, tmax):
    # base = Anteil der Höhe von unten, der ganz gefüllt ist; Bäume ragen bis tmin..tmax (Anteil von unten)
    m = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(m)
    d.rectangle([0, int(h * (1 - base)), w, h], fill=255)
    for cx in range(-40, w + 40, 14): # dichtes Unterholz/Kronendach hinter den Bäumen, damit kein Himmel durchscheint
        r = random.uniform(0.03, 0.05) * w
        cy = h * (1 - base) - random.uniform(0.0, (tmin - base) * 0.8) * h
        d.ellipse([cx - r, cy - r * 0.8, cx + r, cy + r * 3], fill=255)
    x = -20
    while x < w + 20:
        top = h * (1 - random.uniform(tmin, tmax))
        ground = h * (1 - base) + 10
        if random.random() < 0.6: # Fichte: Stufen aus Dreiecken
            bw = random.uniform(0.022, 0.035) * w
            tiers = 5
            for i in range(tiers):
                ty = top + (ground - top) * i / tiers
                by = top + (ground - top) * (i + 1.6) / tiers
                hw = bw * (0.35 + 0.65 * (i + 1) / tiers)
                d.polygon([(x, ty), (x - hw, by), (x + hw, by)], fill=255)
            x += bw * random.uniform(0.9, 1.4)
        else: # Laubbaum: Kronen aus Kreisen
            r = random.uniform(0.025, 0.04) * w
            cy = top + r
            for _ in range(6):
                ox, oy, rr = random.uniform(-r * 0.6, r * 0.6), random.uniform(0, r * 0.8), r * random.uniform(0.6, 0.9)
                d.ellipse([x + ox - rr, cy + oy - rr, x + ox + rr, cy + oy + rr], fill=255)
            d.rectangle([x - r * 0.1, min(cy, ground), x + r * 0.1, ground], fill=255)
            x += r * random.uniform(1.2, 1.7)
    m = m.filter(ImageFilter.GaussianBlur(0.8))
    compose(m, ((46, 70, 58), (24, 38, 30))).save(OUT + name)

def village(w, h):
    m = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(m)
    base = 0.22
    gy = h * (1 - base)
    d.rectangle([0, gy, w, h], fill=255)
    chimneys = []
    x = 30
    houses = []
    while x < w - 60:
        hw = random.uniform(0.06, 0.09) * w
        wall = random.uniform(0.10, 0.15) * h
        roof = random.uniform(0.09, 0.13) * h
        houses.append((x, hw, wall, roof))
        x += hw * random.uniform(1.15, 1.6)
    church_i = len(houses) // 2
    for i, (x, hw, wall, roof) in enumerate(houses):
        if i == church_i: # Kirche mit Zwiebelturm
            cw = hw * 0.9
            d.rectangle([x, gy - wall * 1.3, x + cw, gy], fill=255)
            d.polygon([(x - 6, gy - wall * 1.3), (x + cw / 2, gy - wall * 1.3 - roof * 0.7), (x + cw + 6, gy - wall * 1.3)], fill=255)
            tx = x + cw * 0.5
            tw = cw * 0.28
            tower_top = gy - wall * 1.3 - roof * 1.6
            d.rectangle([tx - tw / 2, tower_top, tx + tw / 2, gy - wall], fill=255)
            # Zwiebel
            r = tw * 0.85
            cy = tower_top - r * 0.6
            d.ellipse([tx - r, cy - r, tx + r, cy + r], fill=255)
            d.polygon([(tx - r * 0.7, cy - r * 0.5), (tx, cy - r * 2.2), (tx + r * 0.7, cy - r * 0.5)], fill=255)
            d.line([(tx, cy - r * 2.2), (tx, cy - r * 3.0)], fill=255, width=4)
            d.line([(tx - r * 0.35, cy - r * 2.7), (tx + r * 0.35, cy - r * 2.7)], fill=255, width=4)
            continue
        top = gy - wall
        d.rectangle([x, top, x + hw, gy], fill=255)
        d.polygon([(x - hw * 0.08, top), (x + hw / 2, top - roof), (x + hw * 1.08, top)], fill=255)
        # Schornstein auf der rechten Dachhälfte
        cx = x + hw * random.uniform(0.62, 0.75)
        slope_y = top - roof * (1 - (cx - (x + hw / 2)) / (hw * 0.58))
        cwid = hw * 0.07
        ctop = slope_y - roof * 0.35
        d.rectangle([cx - cwid, ctop, cx + cwid, slope_y + 4], fill=255)
        chimneys.append([cx / w, ctop / h])
        # Zaun davor
        for fx in range(int(x - hw * 0.2), int(x + hw * 1.2), 12):
            d.rectangle([fx, gy - h * 0.03, fx + 3, gy], fill=255)
        d.line([(x - hw * 0.2, gy - h * 0.022), (x + hw * 1.2, gy - h * 0.022)], fill=255, width=3)
    # ein paar Bäume zwischen den Häusern
    for _ in range(8):
        tx = random.uniform(0, w)
        r = random.uniform(0.02, 0.03) * w
        cy = gy - random.uniform(0.12, 0.2) * h
        for _ in range(5):
            ox, oy, rr = random.uniform(-r * 0.5, r * 0.5), random.uniform(0, r * 0.7), r * random.uniform(0.6, 0.9)
            d.ellipse([tx + ox - rr, cy + oy - rr, tx + ox + rr, cy + oy + rr], fill=255)
        d.rectangle([tx - 3, cy, tx + 3, gy], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(0.7))
    compose(m, ((88, 82, 78), (58, 56, 54))).save(OUT + 'Dorf.png')
    json.dump({'chimneys': chimneys, 'base': base}, open(OUT + 'Dorf_Schornsteine.json', 'w'), indent=1)

def hills(w, h):
    m = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(m)
    pts = [(0, h)]
    for x in range(0, w + 1, 8):
        t = x / w * math.tau
        y = 0.55 + 0.17 * math.sin(t * 1 + 0.6) + 0.09 * math.sin(t * 3 + 1.3) + 0.04 * math.sin(t * 7 + 0.2)
        pts.append((x, h * (1 - y)))
    pts.append((w, h))
    d.polygon(pts, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(1.5))
    compose(m, ((132, 156, 168), (98, 122, 120))).save(OUT + 'Huegel.png')

def smoke():
    s = 64
    m = Image.new('L', (s, s), 0)
    d = ImageDraw.Draw(m)
    d.ellipse([8, 8, s - 8, s - 8], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(7))
    img = Image.new('RGBA', (s, s), (235, 235, 235, 255))
    img.putalpha(m)
    img.save(OUT + 'Rauch.png')

for i in range(3):
    forest('Wald_%d.png' % (i + 1), 1024, 512, 0.55, 0.72, 0.95)
forest('Wald_niedrig.png', 1024, 512, 0.55, 0.6, 0.68)
village(1024, 512)
hills(2048, 512)
smoke()
print('ok')
