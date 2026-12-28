"""Makes looks/seed_head.obj, the seed head that grows among the blades of the silvergrass look.
    python3 make_seed_head.py <addons/grass_kit/looks>
It is 1 m tall (a GrassMesh scales it to the blades): a thin stem that arches and, on top, the seeds, smaller towards
the tip, that hang to one side. Needs numpy."""
import sys
import numpy as np

OUT = sys.argv[1]
luck = np.random.default_rng(4)
p, n, faces = [], [], []


def strip(points, side, widths, up):
    """A ribbon along those points."""
    first = len(p)
    for at, wide in zip(points, widths):
        for k in (-1, 1):
            p.append(at + side * wide * .5 * k)
            normal = up + side * k * .5
            n.append(normal / np.linalg.norm(normal))
    for i in range(len(points) - 1):
        a = first + i * 2
        for t in ((a, a + 1, a + 2), (a + 1, a + 3, a + 2)):
            out = np.dot(np.cross(p[t[1]] - p[t[0]], p[t[2]] - p[t[0]]), up)
            faces.append(t if out >= 0 else (t[0], t[2], t[1]))


def seed(points, side, wide, up):
    """A seed: a leaf of two triangles, widest in the middle."""
    first = len(p)
    p.extend([points[0], points[1] - side * wide * .5, points[1] + side * wide * .5, points[2]])
    n.extend([up / np.linalg.norm(up)] * 4)
    for t in ((first, first + 2, first + 1), (first + 1, first + 2, first + 3)):
        out = np.dot(np.cross(p[t[1]] - p[t[0]], p[t[2]] - p[t[0]]), up)
        faces.append(t if out >= 0 else (t[0], t[2], t[1]))


def stem(t):
    """The stem: it arches towards x."""
    t = np.asarray(t, float)
    return np.stack([.30 * t ** 2.6, t - .10 * t ** 4, .02 * np.sin(t * 5)], -1)


t = np.linspace(0, 1, 6)
strip(stem(t), np.array([.5, 0, .8]), .007 * (1 - .6 * t), np.array([-.4, .9, .3]))
for i in range(34):
    f = i / 33
    base = stem(.70 + .30 * f)
    turn = i * 2.39996 + luck.normal(0, .3)
    out = np.array([np.cos(turn) * .55 + .45, luck.uniform(.2, .8), np.sin(turn) * .8])
    out /= np.linalg.norm(out)
    long = (.085 * (1 - .62 * f) + .012) * luck.uniform(.75, 1.2)
    fall = np.array([.25, -.5, 0]) * long
    points = [base, base + out * long * .55 + fall * .15, base + out * long + fall * .6]
    side = np.cross(out, [0, 1, 0]) + luck.normal(0, .25, 3)
    seed(points, side / np.linalg.norm(side), .016 * (1 - .3 * f), out * .5 + np.array([0, .8, 0]))
p, n = np.array(p), np.array(n)
p /= p[:, 1].max()
with open(f'{OUT}/seed_head.obj', 'w') as f:
    f.write('o seed_head\n')
    f.writelines('v %.4f %.4f %.4f\n' % tuple(v) for v in p)
    f.writelines('vn %.3f %.3f %.3f\n' % tuple(v) for v in n)
    f.writelines('f ' + ' '.join(f'{i + 1}//{i + 1}' for i in t) + '\n' for t in faces)
print('seed_head', len(faces), 'triangles')
