"""Probe the rain arc in linear light, including the existing reflected march."""
from pathlib import Path
import sys
import unittest

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT), str(ROOT/"out"/"qa-deps")]
from tools import air_checks


class RainLightChecks(unittest.TestCase):
    setUp = air_checks.AirChecks.setUp
    render = air_checks.AirChecks.render

    def test_angle_and_color_order(self):
        response = self.render("""
            float radius=radians(35.0+24.0*texcoord.x);
            color=vec4(hnRainArc(cos(radius)),1.0);
        """)[0, :, :3]
        radii = 35.0 + 24.0 * (np.arange(len(response)) + 0.5) / len(response)
        first = radii[response.argmax(axis=0)]
        outer = response[radii > 48]
        second = radii[radii > 48][outer.argmax(axis=0)]
        np.testing.assert_allclose(first, [42.2, 41.2, 40.2], atol=0.25)
        np.testing.assert_allclose(second, [51.0, 52.2, 53.5], atol=0.25)
        self.assertTrue(0.10 < outer.max() < 0.33 * response.max())
        self.assertEqual(response[(radii > 44) & (radii < 48)].max(), 0.0)

    def test_sunlit_fragments(self):
        # Keep the angle and sky fixed while sampling different parts of
        # the same rain front. The two views differ only in solar access.
        probe = """
            vec3 origin=vec3(900.0*p.x,65.0,900.0*p.y);
            vec3 light=vec3(0.0,sin(radians(20.0)),cos(radians(20.0)));
            vec3 dir=vec3(0.0,sin(radians(22.2)),-cos(radians(22.2)));
            vec3 fog=hnCurtain(vec3(0.0),dir,DISTANCE,light,0.55,
                               frameTimeCounter,origin,REFLECTED);
            color=vec4(fog,1.0);
        """
        for reflected in ("true", "false"):
            code = probe.replace("REFLECTED", reflected)
            near = code.replace("DISTANCE", "18.0")
            np.testing.assert_array_equal(self.render(near, wet=0.55)[..., :3], 0.0)
            far = code.replace("DISTANCE", "230.0")
            sunlit = self.render(far, wet=0.55)
            # A shelter-weighted 0.55 in full rain cannot open a sun gap.
            dark = self.render(far, wet=1.0)
            extra = sunlit[..., :3] - dark[..., :3]
            self.assertGreater(extra[..., 0].max(), 0.04)
            self.assertGreater(extra[..., 0].max(), 2.0 * extra[..., 2].max())
            self.assertTrue(0.01 < (extra[..., 0] > 0.02).mean() < 0.80)
            np.testing.assert_allclose(sunlit, self.render(far, wet=0.55, camera=(32,65,32)),
                                       atol=0.0001)
            self.assertEqual(self.render(far, wet=0.55, curtains=0)[..., :3].max(), 0.0)


if __name__ == "__main__":
    unittest.main(verbosity=2)
