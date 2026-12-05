import unittest
import json
import struct
from setup_earth_tree_models import inspect_glb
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


def fixture_glb(required=(), used=(), **extra):
    doc = {"asset": {"version": "2.0"},
           "extensionsRequired": list(required), "extensionsUsed": list(used),
           "accessors": [{"count": 300}],
           "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
           **extra}
    payload = json.dumps(doc).encode("utf-8")
    payload += b" " * (-len(payload) % 4)
    return struct.pack("<4sIII4s", b"glTF", 2, 20+len(payload), len(payload), b"JSON") + payload


class TreeExtensionTests(unittest.TestCase):
    def test_builtin_material_extensions_are_allowed(self):
        extensions = ["KHR_texture_transform", "KHR_materials_specular", "KHR_materials_ior"]
        self.assertEqual(inspect_glb(fixture_glb(extensions, extensions)), 100)

    def test_unknown_required_extension_has_specific_error(self):
        with self.assertRaisesRegex(ValueError, "Unsupported required GLB extensions: EXT_unknown"):
            inspect_glb(fixture_glb(["EXT_unknown"]))

    def test_decoder_extensions_rejected_even_if_optional(self):
        with self.assertRaisesRegex(ValueError, "KHR_draco_mesh_compression"):
            inspect_glb(fixture_glb(used=["KHR_draco_mesh_compression"]))

    def test_animated_tree_rejected(self):
        with self.assertRaisesRegex(ValueError, "skins or animations"):
            inspect_glb(fixture_glb(animations=[{}]))


if __name__ == "__main__":
    unittest.main()
