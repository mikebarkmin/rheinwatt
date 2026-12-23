"""Street cross-sections from map tags: python3 tests/test_streets.py"""
import os, sys, unittest
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools"))
from street_profile import FIELDS, fit, profile


def cs(**t): return dict(zip(FIELDS, profile({k.replace("__", ":"): v for k, v in t.items()})))


class Streets(unittest.TestCase):
    def test_protected_lane(self):                 # as on Hansaallee
        s = cs(highway="tertiary", oneway="yes", lanes="1", cycleway__right="lane", cycleway__right__lane="exclusive", cycleway__right__separation__left="flex_post;bump", parking__left="yes", sidewalk="right")
        self.assertEqual((s["lanes"], s["bike_r"], s["bike_l"], s["park_l"], s["park_r"], s["walk_l"], s["centre"]), (1, 21, 0, 20, 0, 0, 2))
        self.assertTrue(60 <= s["drive"] <= 72)

    def test_two_way(self):
        s = cs(highway="secondary", lanes="2")
        self.assertEqual((s["drive"], s["lanes"], s["against"], s["centre"]), (65, 1, 1, 1))
        self.assertEqual(cs(highway="secondary", lanes="4", lane_markings="no")["centre"], 0)

    def test_mapped_width_wins(self):
        self.assertEqual(cs(highway="residential", width="7.2")["drive"], 72)
        self.assertEqual(cs(highway="path", width="1,5 m")["drive"], 15)
        self.assertGreater(cs(highway="secondary", oneway="yes", lanes="1", width="3", cycleway__right="lane")["drive"], 44)    # the width of one lane only

    def test_types_differ(self):
        w = [cs(highway=k)["drive"] for k in ("path", "cycleway", "service", "residential", "tertiary", "primary")]
        self.assertEqual(w, sorted(w))
        self.assertEqual(cs(highway="cycleway")["walk_r"], 0)

    def test_fit(self):
        t = {"highway": "residential", "oneway": "yes"}
        wide = dict(zip(FIELDS, fit(profile(t), "residential", 7, 7)))
        self.assertEqual((wide["park_r"], wide["park_l"]), (20, 20))
        narrow = dict(zip(FIELDS, fit(profile(t), "residential", 2.6, 2.6)))
        self.assertEqual((narrow["park_r"], narrow["park_l"]), (0, 0))
        self.assertLessEqual(narrow["drive"] + narrow["walk_r"] + narrow["walk_l"], 54)
        told = dict(zip(FIELDS, fit(profile({**t, "parking:both": "no"}), "residential", 7, 7)))
        self.assertEqual((told["park_r"], told["park_l"]), (0, 0))

    def test_country(self):                        # no pavements between fields unless the map has them
        for t, walks in (({"highway": "residential"}, 0), ({"highway": "tertiary"}, 0), ({"highway": "residential", "sidewalk": "both", "sidewalk:both:width": "2"}, 20)):
            lane = dict(zip(FIELDS, fit(profile(t), t["highway"], 14, 14, True)))
            self.assertEqual((lane["walk_r"], lane["walk_l"], lane["park_r"], lane["park_l"]), (walks, walks, 0, 0))

    def test_room_between_houses(self):            # a street gives way to a wall, and is narrower where that is not enough
        try: import numpy as np, shapely, street_room
        except ImportError: self.skipTest("needs numpy, shapely and zstandard")
        flat = type("Flat", (), {"at": lambda self, p: np.zeros(len(p))})(); wide = lambda t, k: 5.5
        def street(*boxes):
            homes = shapely.STRtree([shapely.box(*b) for b in boxes]), np.zeros(len(boxes)), np.full(len(boxes), 6.0)
            ways, xz = {1: [{"highway": "residential"}, "residential", [0, 1]]}, [(0.0, 0.0), (80.0, 0.0)]
            street_room.shift(ways, xz, homes, flat, wide); P, ns = np.array(xz), ways[1][2]
            return street_room.free(P[ns[:-1]], P[ns[1:]], homes, np.zeros(len(ns) - 1)).min(), street_room.split([tuple(ways[1])], P, homes, flat, wide)
        least, parts = street((30, 1.5, 50, 12))
        self.assertGreater(least, 2.6); self.assertEqual(len(parts), 1)
        least, parts = street((30, 1.5, 50, 12), (30, -12, 50, -2.0))
        self.assertGreater(least, 1.4); self.assertEqual(sum("room" in t for t, _, _ in parts), 1)
        least, parts = street((30, -10, 50, 10))   # a passage stays where it is
        self.assertEqual((least, len(parts)), (street_room.FAR, 1))
        self.assertEqual(street_room.squeeze([55, 0, 0, 0, 0, 20, 0, 22, 22, 0], (1.8, 3.0), False), [34, 0, 0, 0, 0, 0, 0, 0, 13, 0])


if __name__ == "__main__": unittest.main()
