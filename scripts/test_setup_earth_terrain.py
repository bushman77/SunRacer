import base64
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import setup_earth_terrain as setup


class EarthSetupTest(unittest.TestCase):
    def test_empty_and_verified_pair(self):
        with tempfile.TemporaryDirectory() as tmp:
            core, js = Path(tmp) / "core", Path(tmp) / "js"
            core.write_text("none\n")
            names = ("DEM_BASE64", "DEM_SHA256", "DEM_DATUM_M", "DEM_ATTRIBUTION")
            def write_js(values):
                js.write_text("\n".join(f"export const {k} = {json.dumps(v)}"
                                        for k, v in zip(names, values)))
            write_js([None] * 4)
            self.assertIsNone(setup.read_local_pair(core, js))
            raw = bytes(323 * 323 * 2)
            payload = base64.b64encode(raw).decode()
            digest = hashlib.sha256(raw).hexdigest()
            core.write_text(payload)
            write_js([payload, digest, 1234.0, "test attribution"])
            self.assertEqual(setup.read_local_pair(core, js), digest)
            write_js([payload, "bad", 1234.0, "test attribution"])
            with self.assertRaises(ValueError):
                setup.read_local_pair(core, js)

    def test_offline_download_never_uses_network(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "source.tif"
            with patch("setup_earth_terrain.urllib.request.urlopen") as fetch:
                with self.assertRaises(FileNotFoundError):
                    setup.download("https://example.invalid", path, True)
                path.write_bytes(b"cached")
                setup.download("https://example.invalid", path, True)
                fetch.assert_not_called()

    def test_pack_validation_rejects_corruption(self):
        # Smaller synthetic level-zero dataset; same format and validator.
        with tempfile.TemporaryDirectory() as tmp, patch.object(setup, "LEVEL", 0):
            directory = Path(tmp)
            source_digest = "a" * 64
            revision = "etopo2022-v1-60s-cube-bilinear-v1-" + source_digest
            manifest = {"format": 1, "body_id": "earth", "datum": "EGM2008",
                        "algorithm": "cube-bilinear-v1", "side": 33,
                        "tile_bytes": 4356, "encoding": "int32-le-decimetres",
                        "nodata": -2147483648, "max_level": 0,
                        "source": setup.SOURCE_NAME, "source_url": setup.SOURCE_URL,
                        "source_sha256": source_digest, "revision": revision, "packs": []}
            for face in setup.FACES:
                name = f"L00_{face}.bin"
                path = directory / name
                path.write_bytes(bytes(4356))
                manifest["packs"].append({"level": 0, "face": face, "file": name,
                                          "bytes": 4356, "sha256": setup.sha256(path),
                                          "nodata_samples": 0})
            (directory / "manifest.json").write_text(json.dumps(manifest))
            self.assertEqual(setup.verify_packs(directory), revision)
            (directory / "L00_px.bin").write_bytes(b"x" * 4356)
            with self.assertRaises(ValueError):
                setup.verify_packs(directory)


if __name__ == "__main__":
    unittest.main()
