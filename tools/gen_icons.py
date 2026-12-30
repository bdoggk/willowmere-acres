"""Draw the skill icons (white silhouettes on transparent) into icons/.

Run from the project folder:  python3 tools/gen_icons.py
"""
import math
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "icons")
os.makedirs(OUT, exist_ok=True)
S = 512
W = (255, 255, 255, 255)
T = (0, 0, 0, 0)


def new():
    im = Image.new("RGBA", (S, S), T)
    return im, ImageDraw.Draw(im)


def leafshape(d, cx, cy, ln, wd, ang, fill=W):
    pts = []
    for i in range(41):
        t = i / 40
        pts.append((t * ln, wd * math.sin(math.pi * t) ** 0.9))
    for i in range(41):
        t = 1 - i / 40
        pts.append((t * ln, -wd * math.sin(math.pi * t) ** 0.9))
    ca, sa = math.cos(ang), math.sin(ang)
    d.polygon([(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts], fill=fill)


def save(im, name):
    im.resize((128, 128), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))


def star_pts(cx, cy, r1, r2, n=5, rot=-math.pi / 2):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = rot + i * math.pi / n
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


# leaf
im, d = new()
leafshape(d, 110, 400, 380, 120, -math.pi / 4)
d.line([(110, 400), (360, 150)], fill=T, width=14)
d.line([(60, 450), (130, 380)], fill=W, width=22)
save(im, "leaf")
# drop
im, d = new()
d.ellipse([136, 196, 376, 436], fill=W)
d.polygon([(256, 60), (150, 260), (362, 260)], fill=W)
d.ellipse([190, 280, 240, 360], fill=T)
save(im, "drop")
# sack
im, d = new()
d.rounded_rectangle([120, 190, 392, 450], 90, fill=W)
d.polygon([(190, 200), (322, 200), (360, 110), (152, 110)], fill=W)
d.rectangle([180, 170, 332, 192], fill=T)
d.line([(200, 290), (312, 290)], fill=T, width=14)
save(im, "sack")
# wheat
im, d = new()
d.line([(256, 470), (256, 120)], fill=W, width=18)
for i in range(5):
    y = 150 + i * 62
    leafshape(d, 256, y + 40, 105, 30, -math.pi / 2 - 0.65)
    leafshape(d, 256, y + 40, 105, 30, -math.pi / 2 + 0.65)
leafshape(d, 256, 160, 100, 28, -math.pi / 2)
save(im, "wheat")
# gear
im, d = new()
pts = []
for i in range(48):
    a = i / 48 * 2 * math.pi
    r = 200 if (i // 3) % 2 == 0 else 160
    pts.append((256 + math.cos(a) * r, 256 + math.sin(a) * r))
d.polygon(pts, fill=W)
d.ellipse([186, 186, 326, 326], fill=T)
save(im, "gear")
# sun
im, d = new()
d.ellipse([160, 160, 352, 352], fill=W)
for i in range(10):
    a = i / 10 * 2 * math.pi
    d.line([(256 + math.cos(a) * 130, 256 + math.sin(a) * 130), (256 + math.cos(a) * 225, 256 + math.sin(a) * 225)], fill=W, width=30)
save(im, "sun")
# heart
im, d = new()
d.ellipse([86, 110, 266, 290], fill=W)
d.ellipse([246, 110, 426, 290], fill=W)
d.polygon([(96, 240), (416, 240), (256, 440)], fill=W)
save(im, "heart")
# egg
im, d = new()
d.ellipse([136, 200, 376, 450], fill=W)
d.ellipse([166, 60, 346, 360], fill=W)
d.polygon([(140, 330), (372, 330), (330, 180), (182, 180)], fill=W)
save(im, "egg")
# bottle
im, d = new()
d.rounded_rectangle([166, 210, 346, 460], 50, fill=W)
d.polygon([(166, 250), (346, 250), (296, 150), (216, 150)], fill=W)
d.rectangle([216, 70, 296, 160], fill=W)
d.rectangle([196, 300, 316, 380], fill=T)
save(im, "bottle")
# star
im, d = new()
d.polygon(star_pts(256, 270, 220, 95), fill=W)
save(im, "star")
# paw
im, d = new()
d.ellipse([150, 250, 362, 440], fill=W)
for cx, cy in [(130, 220), (210, 140), (302, 140), (382, 220)]:
    d.ellipse([cx - 48, cy - 58, cx + 48, cy + 58], fill=W)
save(im, "paw")
# pot
im, d = new()
d.rounded_rectangle([110, 220, 402, 430], 60, fill=W)
d.rectangle([90, 200, 422, 240], fill=W)
d.rectangle([210, 160, 302, 200], fill=W)
d.rectangle([40, 250, 110, 280], fill=W)
d.rectangle([402, 250, 472, 280], fill=W)
for x in [190, 256, 322]:
    d.arc([x - 30, 40, x + 30, 150], 100, 260, fill=W, width=14)
save(im, "pot")
# moon
im, d = new()
d.ellipse([90, 80, 430, 420], fill=W)
d.ellipse([190, 40, 510, 360], fill=T)
d.polygon(star_pts(400, 380, 50, 20), fill=W)
save(im, "moon")
# coin
im, d = new()
d.ellipse([86, 86, 426, 426], fill=W)
d.ellipse([126, 126, 386, 386], fill=T)
d.ellipse([150, 150, 362, 362], fill=W)
d.rectangle([236, 186, 276, 326], fill=T)
save(im, "coin")
# fish
im, d = new()
d.ellipse([90, 170, 380, 350], fill=W)
d.polygon([(340, 260), (460, 160), (460, 360)], fill=W)
d.ellipse([150, 225, 185, 260], fill=T)
save(im, "fish")
# flower
im, d = new()
for i in range(6):
    a = i / 6 * 2 * math.pi
    cx, cy = 256 + math.cos(a) * 110, 230 + math.sin(a) * 110
    d.ellipse([cx - 70, cy - 70, cx + 70, cy + 70], fill=W)
d.ellipse([196, 170, 316, 290], fill=T)
d.ellipse([214, 188, 298, 272], fill=W)
d.line([(256, 340), (256, 490)], fill=W, width=22)
save(im, "flower")
# house
im, d = new()
d.polygon([(256, 70), (460, 250), (52, 250)], fill=W)
d.rectangle([110, 240, 402, 450], fill=W)
d.rectangle([220, 330, 292, 450], fill=T)
d.rectangle([330, 100, 380, 200], fill=W)
save(im, "house")
# lock
im, d = new()
d.rounded_rectangle([140, 230, 372, 440], 30, fill=W)
d.arc([170, 90, 342, 300], 180, 360, fill=W, width=40)
d.line([(190, 195), (190, 240)], fill=W, width=40)
d.line([(322, 195), (322, 240)], fill=W, width=40)
d.ellipse([236, 300, 276, 340], fill=T)
save(im, "lock")
print("icons written")

# ---- Seeds & Soil branch ----
# carrot
im, d = new()
d.polygon([(150, 170), (330, 200), (210, 470)], fill=W)
d.ellipse([150, 140, 330, 230], fill=W)
for a in (-0.5, 0.0, 0.5):
    leafshape(d, 245, 160, 140, 34, -math.pi / 2 + a)
for y in (260, 320, 380):
    d.line([(200, y), (240, y + 10)], fill=T, width=10)
save(im, "carrot")
# tomato
im, d = new()
d.ellipse([90, 150, 422, 450], fill=W)
d.ellipse([140, 210, 200, 280], fill=T)
for a in range(5):
    ang = -math.pi / 2 + a * 2 * math.pi / 5
    leafshape(d, 256, 160, 90, 22, ang)
d.rectangle([248, 70, 264, 160], fill=W)
save(im, "tomato")
# pumpkin
im, d = new()
for x0, x1 in ((80, 260), (252, 432), (160, 352)):
    d.ellipse([x0, 170, x1, 440], fill=W)
d.line([(190, 190), (190, 420)], fill=T, width=10)
d.line([(322, 190), (322, 420)], fill=T, width=10)
d.polygon([(240, 180), (272, 180), (300, 80), (276, 72)], fill=W)
save(im, "pumpkin")
# strawberry
im, d = new()
d.polygon([(110, 200), (402, 200), (256, 470)], fill=W)
d.ellipse([110, 150, 402, 330], fill=W)
for x, y in ((190, 250), (256, 230), (322, 250), (220, 320), (292, 320), (256, 390)):
    d.ellipse([x - 10, y - 14, x + 10, y + 14], fill=T)
for a in (-0.9, -0.3, 0.3, 0.9):
    leafshape(d, 256, 160, 110, 26, -math.pi / 2 + a)
save(im, "berry")
# corn
im, d = new()
d.ellipse([186, 60, 326, 420], fill=W)
for y in range(110, 400, 44):
    d.line([(196, y), (316, y)], fill=T, width=8)
d.line([(256, 70), (256, 410)], fill=T, width=8)
leafshape(d, 250, 460, 300, 60, -math.pi / 2 - 0.55)
leafshape(d, 262, 460, 300, 60, -math.pi / 2 + 0.55)
save(im, "corn")
# lavender
im, d = new()
for cx, top in ((176, 110), (256, 60), (336, 110)):
    d.line([(cx, top + 60), (256, 470)], fill=W, width=14)
    for k in range(6):
        y = top + k * 34
        d.ellipse([cx - 26 + k, y, cx + 26 - k, y + 44], fill=W)
save(im, "lavender")
# compost (shovel + pile)
im, d = new()
d.pieslice([60, 260, 452, 620], 180, 360, fill=W)
d.line([(330, 60), (250, 300)], fill=W, width=26)
d.polygon([(205, 280), (300, 310), (270, 400), (190, 375)], fill=W)
for x, y in ((140, 400), (220, 420), (330, 410), (380, 430)):
    d.ellipse([x - 14, y - 14, x + 14, y + 14], fill=T)
save(im, "compost")
# flask (growth tonic)
im, d = new()
d.rectangle([210, 60, 302, 200], fill=W)
d.polygon([(210, 190), (302, 190), (430, 440), (82, 440)], fill=W)
d.rounded_rectangle([82, 380, 430, 460], 30, fill=W)
d.rectangle([196, 50, 316, 80], fill=W)
d.polygon([(160, 330), (352, 330), (390, 410), (122, 410)], fill=T)
d.ellipse([220, 350, 250, 380], fill=W)
d.ellipse([280, 370, 300, 390], fill=W)
save(im, "flask")

# ---- item wheel: tools and implements ----
# hand (open palm)
im, d = new()
d.rounded_rectangle([150, 230, 380, 470], 70, fill=W)
for i, (x, top) in enumerate(((160, 130), (215, 70), (272, 60), (328, 95))):
    d.rounded_rectangle([x - 4, top, x + 46, 300], 25, fill=W)
d.rounded_rectangle([60, 250, 120, 300], 25, fill=W)
d.polygon([(70, 250), (120, 230), (190, 330), (150, 380)], fill=W)
save(im, "hand")
# hoe
im, d = new()
d.line([(110, 470), (360, 110)], fill=W, width=30)
d.polygon([(330, 60), (470, 120), (450, 170), (350, 140)], fill=W)
save(im, "hoe")
# watering can
im, d = new()
d.rounded_rectangle([110, 200, 340, 430], 30, fill=W)
d.polygon([(330, 330), (460, 170), (485, 190), (345, 380)], fill=W)
d.ellipse([440, 140, 500, 200], fill=W)
d.arc([150, 110, 300, 290], 180, 360, fill=W, width=26)
d.rectangle([60, 240, 110, 300], fill=W)
save(im, "can")
# potato
im, d = new()
d.ellipse([90, 150, 430, 400], fill=W)
for x, y in ((190, 230), (300, 210), (250, 320), (350, 300)):
    d.ellipse([x - 12, y - 9, x + 12, y + 9], fill=T)
save(im, "potato")
# plow
im, d = new()
d.rectangle([60, 140, 452, 180], fill=W)
for x in (130, 256, 382):
    d.polygon([(x - 20, 180), (x + 20, 180), (x + 50, 400), (x - 40, 430)], fill=W)
save(im, "plow")
# seeder
im, d = new()
d.polygon([(100, 100), (412, 100), (360, 300), (152, 300)], fill=W)
d.rectangle([140, 300, 372, 330], fill=W)
for x in (170, 230, 290, 350):
    d.rectangle([x - 10, 330, x + 10, 420], fill=W)
    d.ellipse([x - 14, 440, x + 14, 468], fill=W)
save(im, "seeder")
# harvester header
im, d = new()
d.rectangle([60, 300, 452, 360], fill=W)
for x in range(80, 452, 50):
    d.polygon([(x, 300), (x + 20, 300), (x + 10, 250)], fill=W)
d.ellipse([140, 120, 372, 300], outline=W, width=24)
for a in range(0, 360, 45):
    ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
    d.line([(256, 210), (256 + 110 * ca, 210 + 85 * sa)], fill=W, width=12)
save(im, "harvester")
# sprayer
im, d = new()
d.rounded_rectangle([150, 80, 362, 230], 40, fill=W)
d.rectangle([40, 250, 472, 280], fill=W)
d.rectangle([246, 230, 266, 250], fill=W)
for x in range(70, 472, 60):
    d.polygon([(x, 280), (x - 30, 420), (x + 30, 420)], fill=W)
save(im, "sprayer")
# cloud
im, d = new()
d.ellipse([60, 230, 240, 410], fill=W)
d.ellipse([140, 120, 340, 320], fill=W)
d.ellipse([280, 200, 460, 410], fill=W)
d.rounded_rectangle([130, 270, 390, 410], 40, fill=W)
save(im, "cloud")
# snowflake
im, d = new()
for a in range(0, 180, 60):
    ca, sa = math.cos(math.radians(a + 90)), math.sin(math.radians(a + 90))
    for s in (-1, 1):
        d.line([(256, 256), (256 + s * 190 * ca, 256 + s * 190 * sa)], fill=W, width=34)
        d.ellipse([256 + s * 190 * ca - 17, 256 + s * 190 * sa - 17, 256 + s * 190 * ca + 17, 256 + s * 190 * sa + 17], fill=W)
        bx, by = 256 + s * 115 * ca, 256 + s * 115 * sa
        for t in (-50, 50):
            r = math.radians(a + 90 + t)
            d.line([(bx, by), (bx + s * 75 * math.cos(r), by + s * 75 * math.sin(r))], fill=W, width=28)
save(im, "snow")
# lightning bolt (energy)
im, d = new()
pts = [(300, 60), (130, 290), (240, 290), (205, 455), (385, 215), (268, 215)]
d.polygon(pts, fill=W)
d.line(pts + pts[:2], fill=W, width=36, joint="curve")
save(im, "bolt")
# smiling face (mood)
im, d = new()
d.ellipse([56, 56, 456, 456], fill=W)
d.ellipse([160, 175, 212, 245], fill=T)
d.ellipse([300, 175, 352, 245], fill=T)
d.chord([150, 200, 362, 390], 10, 170, fill=T)
save(im, "smile")
