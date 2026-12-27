"""Formen der fuenf Waffen, nachgezeichnet von einem Bild. Punkte in Bildpixeln, gebaut wird in Metern:
x zeigt nach vorn, y nach oben, z nach rechts."""
import math
import numpy as np
from backen import extrude, tube

class Gun:
    def __init__(self, name, scale, origin):
        self.name, self.k, self.o, self.pieces, self.points = name, scale, np.array(origin, float), [], {}
    def at(self, x, y, z=0.): return np.array([(x - self.o[0]) / self.k, (self.o[1] - y) / self.k, z])
    def flat(self, pts): return [tuple(self.at(*p)[:2]) for p in pts]
    def plate(self, pts, w, mat, bevel=.0015, holes=(), z=0., soft=.001, part='Body', steps=2): self.pieces.append(extrude(self.flat(pts), w, bevel, mat, part, [self.flat(h) for h in holes], z, soft, steps))
    def bar(self, x0, y0, x1, y1, w, mat, **k): self.plate([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], w, mat, **{'soft': 0., 'bevel': .0008, 'steps': 1, **k})
    def rod(self, y, pts, mat, z=0., seg=22, part='Body', cap=True):
        """Drehteil laengs: pts = (x, Radius) in Pixeln."""
        self.pieces.append(tube([(self.at(x, y, z), r / self.k, r / self.k) for x, r in pts], mat, part, seg, cap=cap))
    def loft(self, pts, mat, part='Body', seg=22, z=0.): self.pieces.append(tube([(self.at(x, y, z), h / self.k, w, e) for x, y, h, w, e in pts], mat, part, seg))
    def pin(self, x, y, r, w, mat, z=0., part='Body', seg=14): c = self.at(x, y, z); b = min(.0008, r / self.k * .3); r /= self.k; self.pieces.append(tube([(c + [0, 0, s], q, q) for s, q in ((-w / 2, r - b), (-w / 2 + b, r), (w / 2 - b, r), (w / 2, r - b))], mat, part, seg))
    def wire(self, pts, r, mat, part='Body', z=0., seg=8, flat=1.): self.pieces.append(tube([(self.at(x, y, z), r, r * flat) for x, y in pts], mat, part, seg))
    def rail(self, x0, x1, y, w=.0212, mat='poly', up=1, part='Body'):
        """Picatinny-Schiene."""
        h = .0022 * self.k; self.bar(x0, y - h * .4, x1, y + h * 1.6, w * .72, mat, part=part); n = int((x1 - x0) / self.k / .01)
        for i in range(n): a = x0 + (i + .25) * (x1 - x0) / n; self.bar(a, y - h * 1.1, a + .0056 * self.k, y + h * .1, w, mat, part=part)
def arc(cx, cy, r, a0, a1, n=8, ry=None): return [(cx + r * math.cos(math.radians(a)), cy - (ry or r) * math.sin(math.radians(a))) for a in np.linspace(a0, a1, n)]

def m4():
    g = Gun('M4', 1302, (600, 152))
    # Schubschaft
    g.plate([(243, 132), (250, 127), (462, 127), (464, 184), (432, 188), (420, 214), (386, 226), (356, 236), (300, 298), (264, 299), (252, 262)], .036, 'poly', .006, [[(290, 206), (372, 200), (350, 222), (300, 262), (282, 262)]], soft=.003, steps=3)
    g.loft([(262, 142, 17, .021, 3), (300, 142, 18, .0235, 3), (440, 142, 18, .0235, 3), (462, 143, 16, .02, 3)], 'poly')
    for y in (160, 172): g.bar(276, y, 446, y + 4, .0385, 'dark')
    g.plate([(238, 134), (250, 130), (268, 300), (258, 300)], .034, 'rubber', .003)
    for i in range(9): g.bar(240 + i * 2, 146 + i * 16, 248 + i * 2, 150 + i * 16, .035, 'dark')
    g.rod(146, [(455, 19), (548, 19)], 'steel'); g.rod(146, [(528, 25), (531, 27), (541, 27), (544, 25)], 'steel')
    for i in range(4): g.bar(470 + i * 16, 162, 478 + i * 16, 167, .008, 'dark')
    # Gehaeuse oben und unten
    g.plate([(540, 124), (560, 113), (800, 113), (800, 178), (548, 178), (540, 168)], .034, 'steel', .005, soft=.0015, steps=3)
    g.loft([(552, 146, 32, .0172, 2.6), (560, 146, 33, .0185, 2.6), (796, 146, 33, .0185, 2.6), (800, 146, 32, .018, 2.6)], 'steel')
    g.plate([(545, 176), (690, 176), (775, 176), (775, 246), (768, 256), (690, 264), (682, 214), (604, 214), (592, 236), (560, 236), (540, 205)], .030, 'steel', .003, soft=.002, steps=3)
    g.plate([(684, 200), (778, 198), (779, 248), (772, 256), (690, 265)], .0335, 'steel', .003, soft=.002)
    for x in (700, 716, 732, 748, 762): g.bar(x, 208, x + 4, 246, .0345, 'steel')
    g.bar(545, 174, 798, 177, .0345, 'dark')
    # Auswurffenster, Schliesshilfe, Bedienteile
    g.bar(655, 136, 742, 162, .008, 'dark', z=.0152); g.bar(660, 139, 738, 159, .0075, 'bare_dark', z=.016, part='Slide'); g.bar(652, 162, 745, 168, .006, 'steel', z=.0178)
    g.plate([(628, 132), (650, 137), (650, 166), (634, 166)], .012, 'steel', .002, z=.018)
    g.loft([(600, 142, 10, .006, 2), (612, 142, 13, .008, 2), (640, 146, 12, .008, 2)], 'steel', z=.0235, seg=14)
    g.plate([(536, 116), (566, 112), (572, 122), (538, 126)], .043, 'steel', .002, part='Slide')
    for x, y, r in ((560, 196, 5), (668, 196, 5), (780, 186, 5), (628, 200, 4)): g.pin(x, y, r, .0325, 'bare')
    for s in (-1, 1): g.pin(585, 196, 9, .005, 'steel', z=s * .0165); g.bar(585, 192, 612, 200, .004, 'steel', z=s * .0182)
    g.pin(690, 190, 9, .005, 'steel', z=.0165); g.plate([(676, 180), (692, 178), (696, 206), (680, 208)], .004, 'steel', .001, z=-.017)
    # Abzug
    g.wire([(604, 214), (606, 246), (616, 256), (668, 258), (684, 250)], .0022, 'steel', flat=2.4); g.wire([(642, 208), (650, 222), (650, 236), (643, 246)], .0021, 'bare', flat=1.6)
    # Griff
    g.loft([(588, 226, 25, .0125, 2.6), (578, 246, 26, .0138, 2.6), (560, 284, 25, .0145, 2.4), (544, 316, 26, .015, 2.4), (528, 342, 29, .0152, 2.6), (524, 348, 27, .014, 2.6)], 'poly', seg=26)
    for i in range(9): g.loft([(574 - i * 5.4, 262 + i * 9.2, 25.6, .0151, 2.4), (572.5 - i * 5.4, 265 + i * 9.2, 25.6, .0151, 2.4)], 'dark', seg=22)
    # Magazin, leicht gebogen
    g.plate([(690, 236), (768, 232), (771, 290), (786, 366), (786, 374), (712, 389), (707, 382), (694, 310)], .0215, 'magazine', .003, part='Mag', soft=.002, steps=3)
    for i in range(6): a = 702 + i * 10.6; g.plate([(a, 268), (a + 5, 267), (a + 8, 310), (a + 21, 372), (a + 16, 373), (a + 3, 312)], .0232, 'magazine', .0008, part='Mag', soft=0)
    g.plate([(705, 374), (788, 358), (791, 373), (711, 391)], .0255, 'magazine', .002, part='Mag')
    # Handschutz mit vier Schienen
    g.loft([(798, 150, 34, .026, 2.3), (806, 150, 36, .0275, 2.3), (1066, 150, 36, .0275, 2.3), (1074, 150, 33, .025, 2.3)], 'poly', seg=28); g.rod(150, [(796, 38), (799, 40), (808, 40), (811, 38)], 'steel')
    g.rail(566, 1070, 110); n = 26
    for i in range(n):
        a = 814 + i * 9.8; g.bar(a, 184, a + 5.6, 193, .0212, 'poly')
        for s in (-1, 1): g.bar(a, 137, a + 5.6, 163, .005, 'poly', z=s * .0288)
    for s in (-1, 1):
        g.bar(812, 141, 1068, 159, .005, 'poly', z=s * .0268)
        for i in range(7): g.bar(822 + i * 35, 122, 842 + i * 35, 128, .004, 'dark', z=s * .0222); g.bar(822 + i * 35, 172, 842 + i * 35, 178, .004, 'dark', z=s * .0222)
    # Kornhalter, Lauf, Muendungsfeuerdaempfer
    g.plate([(1068, 132), (1114, 74), (1132, 74), (1134, 172), (1082, 176), (1078, 142)], .013, 'steel', .002, [[(1092, 126), (1112, 100), (1117, 128)]])
    for s in (-1, 1): g.plate([(1112, 84), (1110, 62), (1117, 58), (1134, 58), (1134, 84)], .0025, 'steel', .0006, z=s * .0068)
    g.pin(1123, 66, 0, .0, 'steel') if False else g.pieces.append(tube([(g.at(1123, 80), .0011, .0011), (g.at(1123, 66), .0011, .0011)], 'bare', 'Body', 8))
    g.rod(152, [(1062, 12), (1140, 12), (1142, 9.5), (1284, 9.5)], 'steel'); g.rod(152, [(1070, 16), (1072, 18), (1090, 18), (1092, 16)], 'steel'); g.rod(152, [(1112, 16), (1114, 18), (1136, 18), (1138, 16)], 'steel')
    g.rod(152, [(1280, 11), (1283, 13.5), (1334, 13.5), (1337, 12)], 'steel'); g.rod(152, [(1330, 8), (1337.6, 8)], 'dark')
    for i in range(6):
        a = i * math.pi / 3; r = .0098; g.pieces.append(tube([(g.at(x, 152) + [0, math.sin(a) * r, math.cos(a) * r], .0016, .0016) for x in (1294, 1326)], 'dark', 'Body', 8))
    g.wire([(1112, 178), (1118, 188), (1128, 180)], .0016, 'steel')
    # Klappkimme
    g.bar(548, 98, 600, 111, .024, 'steel', bevel=.0015, steps=2, part='Irons')
    for s in (-1, 1): g.plate([(566, 100), (570, 74), (590, 74), (594, 100)], .0035, 'steel', .0008, z=s * .0105, part='Irons')
    g.pieces.append(tube([(g.at(578 + dx, 66), r, r) for dx, r in ((-3, .0062), (3, .0062))], 'steel', 'Irons', 20, cap=False)); g.pieces.append(tube([(g.at(578 + dx, 66), r, r) for dx, r in ((3, .0046), (-3, .0046))], 'dark', 'Irons', 20, cap=False)); 
    for dx in (-3, 3):
        a, b = [tube([(g.at(578 + dx, 66), r, r), (g.at(578 + dx + .4, 66), r, r)], 'steel', 'Irons', 20, cap=False) for r in (.0062, .0046)]
        V = np.concatenate([a.p[:20], b.p[:20]]); i = np.arange(20); j = (i + 1) % 20; T = np.concatenate([np.stack([i, j, 20 + j], 1), np.stack([i, 20 + j, 20 + i], 1)]); T = T if dx > 0 else T[:, ::-1]
        from backen import Piece; P = Piece(V, T, 'steel', 'Irons'); f = np.cross(V[P.t[0, 1]] - V[P.t[0, 0]], V[P.t[0, 2]] - V[P.t[0, 0]])[0]; P.t = P.t if f * dx > 0 else P.t[:, ::-1]; g.pieces.append(P)
    g.bar(572, 74, 584, 100, .003, 'steel', part='Irons') if False else None
    for s in (-1, 1): g.plate([(572, 82), (573, 70), (583, 70), (584, 82)], .004, 'steel', .0006, z=s * .0078, part='Irons')
    g.points = dict(Muzzle=g.at(1337, 152), Port=g.at(700, 149, .02), Grip=g.at(560, 286), Fore=g.at(905, 160), Near=g.at(800, 178), Sight=g.at(578, 66), Rail=g.at(610, 108), Magazine=g.at(735, 300), Trigger=g.at(650, 228)); g.slide = .05
    return g

def ak():
    g = Gun('AK', 1213, (560, 470))
    wood = 'wood'
    g.loft([(202, 526, 62, .019, 3), (208, 526, 65, .021, 3), (260, 522, 58, .0215, 2.8), (340, 508, 44, .0205, 2.6), (400, 494, 32, .019, 2.6), (440, 488, 27, .0185, 2.8), (474, 486, 25, .018, 3)], wood, seg=30)
    g.plate([(196, 462), (206, 460), (206, 592), (198, 590)], .037, 'steel', .002); g.wire([(256, 584), (262, 598), (272, 594), (270, 580)], .0015, 'steel')
    # Gehaeuse und Deckel
    g.plate([(468, 440), (800, 446), (800, 505), (640, 512), (470, 508)], .032, 'steel', .0025, soft=.001, steps=2)
    g.loft([(470, 452, 26, .0135, 2.4), (480, 442, 26, .0155, 2.4), (510, 440, 26, .016, 2.4), (740, 440, 26, .016, 2.4), (748, 441, 24, .015, 2.4)], 'steel', seg=26)
    for x in (520, 580, 640): g.loft([(x, 440, 27, .0168, 2.4), (x + 3, 440, 27.6, .0172, 2.4), (x + 10, 440, 27.6, .0172, 2.4), (x + 13, 440, 27, .0168, 2.4)], 'steel', seg=26)
    g.bar(662, 432, 766, 458, .008, 'dark', z=.0135); g.plate([(664, 434), (764, 434), (764, 457), (676, 458)], .0085, 'bare', .002, z=.0145, part='Slide')
    g.loft([(728, 446, 6, .005, 2), (732, 446, 7, .006, 2)], 'bare', part='Slide'); g.pieces.append(tube([(g.at(744, 446, z), .0048, .0048) for z in (.016, .034)] + [(g.at(746, 444, .037), .0035, .0035)], 'bare', 'Slide', 12))
    g.plate([(536, 470), (560, 458), (664, 452), (668, 460), (600, 470), (572, 482), (556, 480)], .003, 'bare_dark', .0008, z=.0172); g.pin(545, 474, 9, .005, 'bare_dark', z=.0168)
    for x, y in ((486, 470), (500, 496), (612, 492), (640, 484), (770, 484), (786, 460), (786, 496)): g.pin(x, y, 4.5, .0335, 'bare_dark')
    # Griff, Abzug, Magazin
    g.loft([(520, 508, 27, .0125, 2.8), (514, 526, 27, .0135, 2.6), (500, 566, 25, .0145, 2.4), (488, 602, 25, .015, 2.4), (482, 624, 26, .0145, 2.6), (480, 630, 23, .0125, 2.6)], wood, seg=26)
    g.wire([(556, 508), (560, 540), (572, 550), (622, 550), (636, 538), (640, 508)], .0018, 'steel', flat=3); g.wire([(598, 506), (606, 520), (604, 532), (594, 540)], .002, 'bare', flat=1.8); g.plate([(636, 508), (648, 508), (644, 542), (636, 542)], .012, 'steel', .001)
    c = []; e = []
    for i in range(12):
        s = i / 11; a = math.radians(4 + 32 * s); x = 690 + 6 * s + 72 * s ** 1.7; y = 498 + 176 * s; h = 39 - 2 * s; c.append((x + h * math.cos(a), y - h * math.sin(a))); e.append((x - h * math.cos(a), y + h * math.sin(a)))
    g.plate(c + e[::-1], .024, 'mag_steel', .003, part='Mag', soft=.001, steps=3)
    for q in (.18, .38, .58, .78):
        r = [tuple(np.array(e[i]) * (1 - q) + np.array(c[i]) * q) for i in range(2, 11)]; r2 = [tuple(np.array(e[i]) * (1 - q - .09) + np.array(c[i]) * (q + .09)) for i in range(2, 11)]; g.plate(r + r2[::-1], .0262, 'mag_steel', .001, part='Mag', soft=0)
    d = unit2(np.array(c[-1]) - e[-1]); n = np.array([-d[1], d[0]]); a, b = np.array(c[-1]) + d * 4, np.array(e[-1]) - d * 4; g.plate([tuple(a - n * 10), tuple(a + n * 7), tuple(b + n * 7), tuple(b - n * 10)], .028, 'mag_steel', .002, part='Mag')
    # Holz-Handschutz, Gasrohr, Lauf
    g.loft([(796, 484, 25, .019, 3), (802, 484, 27, .0215, 3), (850, 484, 27, .0235, 2.8), (900, 480, 23, .0235, 2.8), (978, 476, 21, .021, 2.8), (986, 476, 19, .019, 3)], wood, seg=30)
    g.loft([(862, 437, 16, .0145, 2.6), (868, 437, 18, .0165, 2.6), (972, 440, 18, .0165, 2.6), (980, 441, 16, .0145, 2.6)], wood, seg=26); 
    for s in (-1, 1): [g.bar(x, 443, x + 34, 449, .003, 'dark', z=s * .0157) for x in (884, 932)]
    g.plate([(796, 430), (862, 424), (866, 508), (850, 460), (800, 462)], .03, 'steel', .002); g.plate([(980, 420), (996, 422), (998, 494), (980, 497)], .036, 'steel', .002, soft=.002)
    g.rod(438, [(990, 15), (1078, 15)], 'steel'); g.plate([(1064, 424), (1082, 424), (1106, 456), (1106, 482), (1076, 482), (1066, 456)], .022, 'steel', .003, soft=.002)
    g.rod(471, [(980, 13), (1100, 13), (1102, 11), (1230, 11)], 'steel'); g.rod(488, [(996, 4.2), (1206, 4.2)], 'bare_dark', seg=10)
    g.rod(471, [(1222, 12), (1225, 15), (1244, 15), (1250, 12)], 'steel'); g.rod(471, [(1244, 7), (1250.6, 7)], 'dark')
    # Kimme und Korn
    g.plate([(742, 428), (756, 414), (862, 418), (862, 440), (746, 440)], .024, 'steel', .002, soft=.001)
    g.plate([(752, 414), (760, 404), (850, 410), (850, 418)], .012, 'steel', .001, part='Irons')
    for s in (-1, 1): g.bar(752, 396, 762, 414, .0052, 'steel', z=s * .0048, part='Irons')
    g.plate([(1188, 482), (1192, 456), (1200, 430), (1218, 430), (1222, 456), (1222, 482)], .019, 'steel', .003, soft=.002)
    for s in (-1, 1): g.plate([(1198, 436), (1200, 402), (1206, 396), (1216, 396), (1218, 436)], .0024, 'steel', .0006, z=s * .0084)
    g.pieces.append(tube([(g.at(1209, 434), .0011, .0011), (g.at(1209, 399), .0011, .0011)], 'bare', 'Body', 8))
    g.points = dict(Muzzle=g.at(1250, 471), Port=g.at(715, 446, .018), Grip=g.at(501, 566), Fore=g.at(895, 484), Near=g.at(820, 498), Sight=g.at(757, 399), Rail=g.at(640, 414), Magazine=g.at(725, 590), Trigger=g.at(606, 526)); g.slide = .07
    return g
def unit2(a): return a / np.linalg.norm(a)

def awm():
    g = Gun('Sniper', 942, (520, 785))
    hole = arc(449, 856, 33, 0, 360, 22, 30)[:-1]
    g.plate([(240, 790), (262, 786), (520, 794), (560, 798), (1000, 790), (1000, 834), (940, 838), (840, 836), (770, 838), (700, 856), (580, 850), (575, 866), (520, 868), (508, 900), (496, 926), (470, 930), (440, 912), (400, 905), (372, 888), (300, 884), (300, 916), (244, 916)], .036, 'olive', .009, [hole], soft=.004, steps=4)
    g.loft([(560, 822, 30, .019, 3), (600, 822, 32, .0225, 3), (700, 822, 32, .0235, 3), (900, 814, 24, .023, 3), (990, 812, 22, .0215, 3), (1000, 812, 20, .019, 3)], 'olive', seg=30)
    g.loft([(516, 852, 24, .017, 2.6), (505, 880, 22, .019, 2.6), (492, 910, 22, .0195, 2.6), (486, 924, 19, .017, 2.6)], 'olive', seg=24)
    g.plate([(204, 782), (242, 782), (244, 918), (206, 918)], .037, 'rubber', .006, soft=.003, steps=3); g.bar(238, 784, 246, 917, .0385, 'dark'); g.bar(226, 784, 230, 917, .0382, 'dark')
    g.loft([(258, 782, 9, .012, 2.6), (268, 779, 11, .016, 2.6), (372, 779, 11, .016, 2.6), (384, 783, 8, .012, 2.6)], 'poly'); g.bar(300, 886, 304, 914, .037, 'dark')
    for x, y in ((280, 806), (826, 812), (980, 812), (620, 832), (548, 826), (720, 832)): g.pin(x, y, 6, .048 if x > 560 else .037, 'steel'); g.pin(x, y, 3, .0486 if x > 560 else .0376, 'dark', seg=6)
    # System, Kammerstengel, Lauf
    g.rod(785, [(520, 14), (524, 17), (744, 17), (748, 15)], 'steel', seg=26); g.bar(608, 772, 690, 786, .012, 'dark', z=.0125); g.rod(784, [(606, 12.5), (694, 12.5)], 'bare', z=.0045, part='Slide'); g.rod(785, [(500, 9), (504, 13), (526, 13)], 'steel', part='Slide')
    g.pieces.append(tube([(g.at(540, 788, z), .0042, .0042) for z in (.012, .026)] + [(g.at(538, 800, .036), .0042, .0042), (g.at(536, 814, .042), .004, .004)], 'bare', 'Slide', 12)); g.pieces.append(tube([(g.at(536 + dx, 814 + dy, .042 + dz), r, r) for dx, dy, dz, r in ((0, -2, -.001, .004), (0, 4, .001, .0085), (0, 10, .003, .0095), (0, 16, .005, .008), (0, 19, .006, .003))], 'poly', 'Slide', 16))
    g.rod(784, [(744, 17), (760, 14.5), (900, 12), (1290, 10.5)], 'steel', seg=24); g.rod(784, [(1284, 11), (1288, 14), (1324, 14), (1330, 11)], 'steel'); g.rod(784, [(1324, 5), (1330.6, 5)], 'dark')
    for x in (1296, 1306, 1316): g.bar(x, 778, x + 5, 790, .0302, 'dark')
    # Abzug, Magazin
    g.wire([(522, 862), (530, 874), (572, 876), (584, 866), (586, 850)], .002, 'steel', flat=2.6); g.wire([(552, 846), (558, 856), (556, 866), (549, 871)], .002, 'bare', flat=1.8)
    g.plate([(596, 846), (680, 842), (680, 878), (602, 882)], .026, 'mag_steel', .003, part='Mag', soft=.002); g.plate([(594, 874), (684, 868), (684, 880), (596, 886)], .029, 'poly', .002, part='Mag')
    # Zielfernrohr
    g.bar(530, 762, 740, 772, .02, 'steel', bevel=.0015)
    for x in (590, 690): g.plate([(x - 16, 770), (x - 14, 752), (x + 14, 752), (x + 16, 770)], .022, 'steel', .002); g.rod(724, [(x - 14, 25), (x - 12, 27), (x + 12, 27), (x + 14, 25)], 'steel', seg=28); [g.pin(x + d, 724, 4, .064, 'bare_dark') for d in (-7, 7)]
    g.rod(724, [(470, 21), (473, 24), (512, 24), (516, 22), (540, 20), (560, 17), (740, 17), (800, 27), (806, 28), (862, 28), (866, 26)], 'scope', seg=32); g.rod(724, [(520, 24), (522, 25.5), (548, 25.5), (550, 24)], 'poly', seg=32)
    g.rod(724, [(863, 24), (866.5, 24)], 'glass', seg=28); g.rod(724, [(472, 19), (469.6, 19)], 'glass', seg=28)
    c = g.at(652, 724); k = g.k
    for d in ((0, 1, 0), (0, 0, 1)): d = np.array(d, float); g.pieces.append(tube([(c + d * a / k, r / k, r / k) for a, r in ((10, 15), (22, 15), (23, 12), (26, 12), (27, 14), (37, 14), (39, 12))], 'scope', 'Body', 24))
    # Angelegtes Zweibein
    g.plate([(990, 806), (1034, 806), (1034, 824), (996, 828)], .026, 'steel', .003, soft=.002)
    for s in (-1, 1):
        g.pieces.append(tube([(g.at(*p), r, r) for p, r in (((1020, 820, s * .014), .0055), ((1016, 850, s * .02), .0055), ((1012, 880, s * .026), .0052), ((1012, 882, s * .026), .004), ((1006, 936, s * .036), .004))], 'steel', 'Body', 12)); g.pieces.append(tube([(g.at(*p), r, r) for p, r in (((1006, 932, s * .036), .005), ((1005, 940, s * .037), .0075), ((1004, 948, s * .038), .0075))], 'rubber', 'Body', 12))
    g.points = dict(Muzzle=g.at(1330, 784), Port=g.at(650, 780, .016), Grip=g.at(494, 890), Fore=g.at(800, 828), Near=g.at(700, 850), Sight=g.at(470, 724), Rail=g.at(640, 762), Magazine=g.at(640, 866), Trigger=g.at(557, 860)); g.slide = .09
    return g

def pump():
    g = Gun('Shotgun', 1155, (440, 1058))
    g.loft([(122, 1132, 66, .017, 3), (130, 1131, 68, .0195, 3), (200, 1118, 58, .0205, 2.8), (280, 1100, 42, .0195, 2.6), (320, 1094, 34, .018, 2.4), (346, 1096, 36, .0175, 2.4), (380, 1080, 28, .0175, 2.4), (420, 1064, 27, .018, 2.6), (446, 1060, 28, .0185, 2.8)], 'poly', seg=30)
    g.plate([(112, 1070), (128, 1068), (136, 1200), (120, 1204)], .037, 'rubber', .005, soft=.003, steps=3); g.loft([(352, 1104, 22, .0165, 2.4), (342, 1124, 18, .0165, 2.4), (336, 1142, 14, .014, 2.4), (334, 1148, 9, .009, 2.4)], 'poly', seg=22)
    for i in range(6): g.loft([(372 + i * 7, 1083 - i * 2.6, 29, .0181, 2.4), (374 + i * 7, 1082.4 - i * 2.6, 29, .0181, 2.4)], 'dark', seg=22)
    g.plate([(424, 1040), (446, 1026), (480, 1020), (668, 1024), (668, 1096), (440, 1092), (424, 1080)], .034, 'steel', .007, soft=.004, steps=4)
    g.bar(558, 1036, 636, 1056, .008, 'dark', z=.0135); g.bar(562, 1039, 632, 1053, .0075, 'bare_dark', z=.0145, part='Slide'); g.bar(560, 1086, 650, 1096, .02, 'dark')
    for x, y in ((470, 1078), (520, 1080), (610, 1074)): g.pin(x, y, 5, .0355, 'bare_dark')
    g.wire([(440, 1090), (442, 1112), (454, 1126), (490, 1128), (506, 1116), (510, 1092)], .0022, 'steel', flat=2.8); g.wire([(470, 1092), (478, 1104), (476, 1114), (468, 1121)], .0021, 'bare', flat=1.8); g.plate([(432, 1086), (520, 1088), (514, 1098), (436, 1097)], .02, 'steel', .002)
    g.rod(1045, [(664, 19), (668, 17), (1258, 15), (1262, 13)], 'steel', seg=26); g.rod(1045, [(1256, 10.5), (1262.6, 10.5)], 'dark'); g.rod(1082, [(664, 14), (1176, 14)], 'steel', seg=22); g.rod(1082, [(1172, 15), (1176, 17.5), (1204, 17.5), (1210, 14)], 'steel', seg=24)
    g.plate([(1186, 1034), (1204, 1034), (1204, 1092), (1186, 1092)], .012, 'steel', .003, soft=.002); g.bar(700, 1025, 1230, 1030, .008, 'steel', bevel=.0008); [g.bar(712 + i * 22, 1028, 722 + i * 22, 1034, .006, 'steel') for i in range(24)]
    # Vorderschaft faehrt beim Repetieren
    g.loft([(774, 1082, 24, .02, 2.6), (780, 1082, 27, .0235, 2.6), (972, 1082, 27, .0235, 2.6), (980, 1082, 23, .02, 2.6)], 'poly', part='Slide', seg=30)
    for i in range(12): a = 792 + i * 15; g.loft([(a, 1082, 27, .0236, 2.6), (a + 2, 1082, 29, .0253, 2.6), (a + 7, 1082, 29, .0253, 2.6), (a + 9, 1082, 27, .0236, 2.6)], 'poly', part='Slide', seg=30)
    g.rod(1082, [(978, 16), (1008, 16), (1012, 14.6)], 'poly', part='Slide')
    for s in (-1, 1): g.bar(664, 1078, 780, 1086, .003, 'bare_dark', z=s * .0125, part='Slide')
    # Patrone, die beim Nachladen eingeschoben wird (build_waffen.py versteckt sie danach im Gehaeuse)
    g.rod(1106, [(566, 9), (568, 10), (622, 10), (626, 8)], 'shell', part='Mag'); g.rod(1106, [(558, 11.5), (561, 11.5), (561.5, 10.4), (580, 10.4)], 'brass', part='Mag')
    # Kimme und Korn
    g.bar(500, 1012, 560, 1024, .014, 'steel', part='Irons'); [g.bar(508, 1003, 516, 1014, .0045, 'steel', z=s * .0045, part='Irons') for s in (-1, 1)]
    g.plate([(1218, 1030), (1226, 1006), (1238, 1006), (1242, 1030)], .0024, 'steel', .0005); g.pieces.append(tube([(g.at(1225 + d, 1006), .0014, .0014) for d in (0, 8)], 'bead', 'Body', 10))
    g.points = dict(Muzzle=g.at(1262, 1045), Port=g.at(600, 1046, .018), Grip=g.at(370, 1100), Fore=g.at(876, 1090), Near=g.at(800, 1096), Sight=g.at(512, 1006), Rail=g.at(590, 1021), Magazine=g.at(594, 1106), Trigger=g.at(476, 1108)); g.slide = .085
    return g

def deagle():
    g = Gun('Deagle', 2185, (600, 1235))
    # Schlitten: dreieckiger Querschnitt, oben schmal
    g.plate([(520, 1212), (548, 1204), (1040, 1206), (1050, 1216), (1052, 1262), (1048, 1292), (526, 1290), (516, 1262)], .0265, 'silver', .0055, soft=.002, steps=3)
    g.bar(524, 1262, 1050, 1290, .0305, 'silver', bevel=.003, steps=3, soft=.0008); g.bar(640, 1258, 1046, 1261, .0292, 'silver_dark')
    g.plate([(784, 1216), (1040, 1216), (1040, 1222), (784, 1222)], .0275, 'silver_dark', .0004, soft=0)
    for i in range(12): a = 602 + i * 11; g.plate([(a, 1220), (a + 5, 1220), (a - 6, 1288), (a - 11, 1288)], .0312, 'silver_dark', .0004, soft=0)
    g.bar(706, 1204, 782, 1240, .014, 'dark', z=.0075); g.bar(710, 1209, 780, 1237, .013, 'bare', z=.0078)
    g.rail(800, 1010, 1206, w=.012, mat='silver_dark')
    g.rod(1234, [(1040, 17), (1054, 17)], 'silver', seg=26); g.rod(1234, [(1050, 11), (1054.8, 11)], 'dark', seg=22)
    # Rahmen mit Buegel
    g.plate([(480, 1296), (516, 1284), (1046, 1288), (1044, 1304), (806, 1306), (772, 1312), (764, 1330), (770, 1352), (768, 1390), (752, 1398), (700, 1398), (668, 1384), (652, 1370), (640, 1494), (636, 1506), (506, 1504), (498, 1484), (520, 1420), (546, 1350), (540, 1312), (500, 1310)], .0265, 'silver', .003, [[(664, 1326), (690, 1316), (752, 1316), (746, 1336), (752, 1360), (748, 1380), (704, 1382), (676, 1366)]], soft=.0015, steps=3)
    g.loft([(608, 1318, 48, .013, 3), (598, 1340, 52, .0155, 2.8), (584, 1390, 54, .0172, 2.6), (572, 1440, 58, .0175, 2.6), (566, 1480, 62, .0172, 2.8), (565, 1486, 60, .015, 2.8)], 'grip', seg=30)
    g.wire([(700, 1312), (708, 1330), (708, 1350), (698, 1368)], .0026, 'silver_dark', flat=1.5)
    # Magazin sitzt im Griff
    g.plate([(520, 1360), (630, 1360), (628, 1504), (520, 1504)], .017, 'mag_steel', .001, part='Mag', soft=0); g.plate([(496, 1492), (640, 1496), (640, 1512), (500, 1510)], .025, 'poly', .002, part='Mag', soft=.001)
    # Hahn, Sicherung, Visier
    g.plate([(520, 1262), (510, 1230), (514, 1218), (534, 1222), (540, 1262)], .008, 'steel', .001, soft=.001)
    for s in (-1, 1): g.pin(578, 1240, 17, .006, 'steel', z=s * .0135); g.plate([(560, 1228), (580, 1222), (622, 1236), (620, 1250), (580, 1254)], .004, 'steel', .0012, z=s * .017, soft=.002)
    g.pin(640, 1306, 10, .0275, 'silver_dark'); g.plate([(640, 1364), (658, 1358), (660, 1374), (646, 1380)], .029, 'silver_dark', .002); g.pin(720, 1300, 8, .0285, 'steel')
    for s in (-1, 1): g.plate([(562, 1206), (566, 1190), (584, 1190), (600, 1206)], .0062, 'steel', .0008, z=s * .0058, part='Irons')
    g.plate([(558, 1212), (602, 1212), (600, 1202), (560, 1202)], .018, 'steel', .001, part='Irons'); g.plate([(1002, 1206), (1026, 1191), (1034, 1191), (1036, 1206)], .0036, 'steel', .0006)
    g.points = dict(Muzzle=g.at(1054, 1234), Port=g.at(745, 1222, .014), Grip=g.at(586, 1385), Fore=g.at(590, 1400), Near=g.at(590, 1400), Sight=g.at(575, 1191), Rail=g.at(860, 1202), Magazine=g.at(570, 1450), Trigger=g.at(704, 1340)); g.slide = .03
    # Schlitten und Verschluss bewegen sich beim Schuss: alles ueber dem Rahmen
    for x in g.pieces:
        if x.part == 'Body' and x.p[:, 1].min() > g.at(0, 1293)[1]: x.part = 'Slide'
        elif x.part == 'Irons': pass
    return g

def extras():
    """Aufsaetze im selben Mass, jeder um seinen eigenen Befestigungspunkt."""
    g = Gun('Extra', 1000, (0, 0))
    g.rod(0, [(-22, 14), (-20, 16), (0, 16), (2, 19), (6, 20), (172, 20), (176, 18)], 'poly', part='Silencer', seg=28); g.rod(0, [(172, 6), (176.6, 6)], 'dark', part='Silencer')
    for x in (10, 18, 26, 148, 156, 164): g.rod(0, [(x, 20), (x + 1, 20.8), (x + 4, 20.8), (x + 5, 20)], 'steel', part='Silencer', seg=28)
    g.rod(0, [(-14, 9), (-12, 11), (0, 11), (2, 8.6), (92, 8.6)], 'steel', part='LongBarrel'); g.rod(0, [(90, 9), (93, 11.5), (126, 11.5), (130, 9)], 'steel', part='LongBarrel'); g.rod(0, [(126, 5), (130.6, 5)], 'dark', part='LongBarrel'); [g.bar(x, -4, x + 5, 4, .0236, 'dark', part='LongBarrel') for x in (100, 109, 118)]
    # Reflexvisier: Fuss, Rahmen, Scheibe. Die Mitte der Scheibe liegt 34 mm ueber der Schiene.
    k = 'Reflex'; g.plate([(-34, -2), (34, -2), (34, -9), (-34, -9)], .024, 'poly', .0015, part=k); g.plate([(-30, -8), (30, -8), (26, -17), (-26, -17)], .03, 'poly', .002, part=k)
    for s in (-1, 1): g.plate([(4, -15), (22, -15), (20, -46), (8, -48)], .0022, 'poly', .0006, z=s * .0152, part=k); g.pin(-14, -9, 5, .004, 'steel', z=s * .0135, part=k)
    g.bar(8, -51, 20, -48.6, .0326, 'poly', part=k, bevel=.0008); g.bar(6, -18, 22, -15, .031, 'poly', part=k)
    # Zugschlaufe fuers Schnellmagazin, Patronenhalter fuer die Schrotflinte
    g.wire([(-16, 2), (-18, 14), (-10, 24), (10, 24), (18, 14), (16, 2)], .0025, 'strap', part='Pull', flat=3.2, seg=10)
    g.bar(-52, -12, 52, 12, .003, 'poly', part='Shells', z=-.0015)
    for i in range(6):
        x = -43 + i * 17; g.pieces.append(tube([(g.at(x, y, -.0105), r, r) for y, r in ((-30, .0062), (-28, .0078), (14, .0078))], 'shell', 'Shells', 14)); g.pieces.append(tube([(g.at(x, y, -.0105), r, r) for y, r in ((10, .0081), (26, .0081), (26.5, .009), (29, .009))], 'brass', 'Shells', 14)); g.bar(x - 8.5, -6, x + 8.5, 6, .019, 'poly', part='Shells', z=-.0105)
    return g
ALL = [m4, ak, awm, pump, deagle]
