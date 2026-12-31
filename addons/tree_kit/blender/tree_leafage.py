"""How much sky is seen through a crown, from the side. What makes a tree look thin, as a single number."""

import numpy as np

PIXEL_M = 0.025
HOLE_M = 0.7  # A gap wider than this is not a hole of the crown: it is outside.
MOST_SPOTS = 96  # The most points along the edge of a triangle.
STEP = 8
AT_ONCE = 1000  # How many triangles to work out together.
TURNS = 4  # From how many sides.


def spots_on_triangles(count):
    """`count` points along each edge of a triangle and all inside, as weights of its corners."""
    a, b = np.meshgrid(np.arange(count), np.arange(count), indexing="ij")
    inside = a + b < count
    a, b = (a[inside] + 1 / 3) / count, (b[inside] + 1 / 3) / count
    return np.stack([a, b, 1 - a - b], 1)


def leaf_spots(corners, uvs, alpha):
    """Points on the leaves of some triangles, about one per pixel of the grid, and the triangle of each. `corners`
    (n, 3, 3), `uvs` (n, 3, 2) with v from above, `alpha` the sheet's by rows from above."""
    longest = np.linalg.norm(corners - np.roll(corners, 1, axis=1), axis=2).max(1)
    # Each one by its own size, in a few steps: the same triangle always gives the same points, whatever goes with it.
    counts = np.clip(np.ceil(longest / PIXEL_M / STEP) * STEP, STEP, MOST_SPOTS).astype(int)
    high, wide = alpha.shape
    places, triangles = [np.empty((0, 3), np.float32)], [np.empty(0, int)]
    for count in np.unique(counts):
        weights, same = spots_on_triangles(count), np.flatnonzero(counts == count)
        for start in range(0, len(same), AT_ONCE):
            some = same[start : start + AT_ONCE]
            uv = np.einsum("sc,ncx->nsx", weights, uvs[some])
            row = np.clip((uv[..., 1] % 1.0 * high).astype(int), 0, high - 1)
            column = np.clip((uv[..., 0] % 1.0 * wide).astype(int), 0, wide - 1)
            triangle, spot = np.nonzero(alpha[row, column] > 0.5)
            places.append(np.einsum("sc,scx->sx", weights[spot], corners[some[triangle]]).astype(np.float32))
            triangles.append(some[triangle])
    return np.concatenate(places), np.concatenate(triangles)


def spread(mask, reach):
    """The mask, `reach` pixels wider on every side."""
    for axis in (0, 1):
        sums = np.cumsum(
            np.pad(mask.astype(np.int32), [(reach + 1, reach) if i == axis else (0, 0) for i in (0, 1)]), axis
        )
        size = mask.shape[axis]
        high = np.take(sums, np.minimum(np.arange(size) + 2 * reach + 1, sums.shape[axis] - 1), axis)
        mask = high - np.take(sums, np.arange(size), axis) > 0
    return mask


def whole_of(leaves, reach):
    """The crown with its holes filled: wider and then narrower, only what the leaves surround stays."""
    return ~spread(~spread(leaves, reach), reach)


class Outline:
    """A crown seen from its sides, on a grid. `spots` are points on its leaves (z up)."""

    def __init__(self, spots):
        self.reach = int(HOLE_M / PIXEL_M / 2)
        # How covered it was, and with how many cards, each time that some were let in.
        self.steps = []
        self.sides = []
        for turn in np.arange(TURNS) * np.pi / TURNS:
            across = spots[:, 0] * np.cos(turn) + spots[:, 1] * np.sin(turn)
            x = ((across - across.min()) / PIXEL_M).astype(int) + self.reach + 1
            y = ((spots[:, 2] - spots[:, 2].min()) / PIXEL_M).astype(int) + self.reach + 1
            shape = (y.max() + self.reach + 2, x.max() + self.reach + 2)
            self.sides.append((np.ravel_multi_index((y, x), shape), shape))

    def _masks(self, is_there):
        for at, shape in self.sides:
            leaves = np.zeros(shape[0] * shape[1], bool)
            leaves[at if is_there is None else at[is_there]] = True
            leaves = leaves.reshape(shape)
            yield at, leaves, whole_of(leaves, self.reach)

    def sky(self):
        """How much is seen through, from 0 to 1."""
        return float(np.mean([1 - leaves.sum() / max(whole.sum(), 1) for _, leaves, whole in self._masks(None)]))

    def fill(self, card, first, full):
        """Which cards to keep, `card` being the one of each spot: the `first` ones, and then the ones that cover the
        most sky, a few at a time, until the crown is as `full` as asked or nothing covers any more."""
        is_kept = np.zeros(card.max() + 1, bool)
        is_kept[:first] = True
        while True:
            gains, skies = np.zeros(len(is_kept)), []
            for at, leaves, whole in self._masks(is_kept[card]):
                skies.append(1 - leaves.sum() / max(whole.sum(), 1))
                gains += np.bincount(card, (whole & ~leaves).ravel()[at], len(is_kept))
            gains[is_kept] = 0
            self.steps.append((1 - float(np.mean(skies)), int(is_kept.sum())))
            if np.mean(skies) <= 1 - full or gains.max() == 0:
                return np.flatnonzero(is_kept)
            some = max(4, int(is_kept.sum() * 0.07))
            best = np.argsort(-gains)[:some]
            is_kept[best[gains[best] > 0]] = True
