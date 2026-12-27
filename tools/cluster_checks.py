"""Cross-card, light, and branch continuity probes for small flowering plants."""
import sys
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT / "out" / "qa-deps")]
from tools import flower_checks
import numpy as np


class ClusterChecks(unittest.TestCase):
    # Reuse the exact 16 texel card transform and shadow variant. Binding
    # the fixture here keeps the original single-head tests independent.
    setUpClass = classmethod(flower_checks.FlowerChecks.setUpClass.__func__)
    draw = flower_checks.FlowerChecks.draw

    def test_connected_clusters_and_casting(self):
        for species in range(180, 184):
            with self.subTest(species=species):
                c, n = self.draw(species, pitch=.14)
                shadow, _ = self.draw(species, pitch=.14, caster=True)
                np.testing.assert_array_equal(c[:, :, 3], shadow[:, :, 3])
                mask = n[:, :, 3] > .5
                self.assertGreater(mask.sum(), 1900)
                np.testing.assert_allclose(np.linalg.norm(n[mask, :3], axis=1), 1., atol=2.e-5)
                # No empty scanlines between the rooted stalk and the
                # highest flower, even when the original tile has no stem
                # at the new plant's projected X coordinate.
                rows = mask.any(axis=1).nonzero()[0]
                self.assertLess(rows[0], 9)
                self.assertGreater(rows[-1], 174)
                self.assertTrue((np.diff(rows)==1).all())

    def test_species_pigments_and_no_atlas_dependency(self):
        for species in range(180, 184):
            with self.subTest(species=species):
                c, n = self.draw(species)
                absent, _ = self.draw(species, flower=False)
                np.testing.assert_array_equal(c, absent)
                upper = (n[:, :, 3]>.5) & (np.arange(256)[:, None]>113)
                self.assertGreater(upper.sum(), 350)
                red, green, blue = c[upper, :3].T
                if species==180:
                    self.assertGreater((blue>red+.3).sum(), 240)
                elif species==181:
                    self.assertGreater((np.minimum(red,blue)>.68).sum(), 110)
                elif species==182:
                    self.assertGreater((red>green+.14).sum(), 250)
                else:
                    self.assertLess(np.mean(np.maximum(red,blue)), .32)

    def test_two_plane_alignment_and_bypass(self):
        for species in range(180, 184):
            with self.subTest(species=species):
                a = self.draw(species, rot=.71)[1][:, :, 3]
                b = self.draw(species, rot=-.71)[1][:, :, 3]
                self.assertLess(np.abs(a-b).sum(), .03*a.sum())
                for options in (dict(reach=15), dict(span=32)):
                    self.assertFalse(self.draw(species, **options)[1][:, :, 3].any())


if __name__ == "__main__":
    unittest.main(verbosity=2)
