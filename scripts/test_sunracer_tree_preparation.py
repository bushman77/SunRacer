import unittest
from pathlib import Path

from prepare_earth_tree_models import command, SPECIMENS


class TreePreparationTests(unittest.TestCase):
    def test_selects_inspected_lowest_source_lods(self):
        self.assertEqual(SPECIMENS, {"pine": "pine_tree_01_b_LOD2", "fir": "fir_tree_01_c_LOD2"})

    def test_blender_command_disables_autoexec_and_bounds_target(self):
        args = command("blender", Path("source.blend"), SPECIMENS["pine"], Path("out.glb"), 1024)
        self.assertIn("--disable-autoexec", args)
        self.assertIn("--python-exit-code", args)
        self.assertEqual(args[args.index("--object")+1], SPECIMENS["pine"])
        self.assertEqual(args[args.index("--target")+1], "14000")
        self.assertEqual(args[args.index("--texture-size")+1], "1024")


if __name__ == "__main__":
    unittest.main()
