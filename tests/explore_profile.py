"""Black-box fresh-pilot, restart and recovery tests in a private Godot directory."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[1]


class ExploreProfile(unittest.TestCase):
    def test_old_pilots_and_new_backup(self):
        with tempfile.TemporaryDirectory(prefix="tyrain-explore-") as temp:
            base = Path(temp)
            env = dict(os.environ, HOME=temp, XDG_DATA_HOME=temp)
            args = ["godot", "--headless", "--path", str(ROOT), "--quit-after", "4"]
            user = base / "godot" / "app_userdata" / "Tyrain 3.0"
            current = user / "explore-v1.json"
            snapshot = user / "explore-v1.json.bak"

            def start():
                proc = subprocess.run(args, cwd=ROOT, env=env, text=True, stdout=subprocess.PIPE,
                                      stderr=subprocess.STDOUT, timeout=100)
                self.assertEqual(proc.returncode, 0, proc.stdout)
                self.assertNotIn("ERROR:", proc.stdout)
                return json.loads(current.read_text())

            # Start with a valid save from the running build, then simulate a
            # played legacy version without a stargate chart.
            old = start()
            old["scrap"] = 2491
            old["arcade"].update(started=True, escort=1, visited=7, taken=["2/boss"])
            del old["arcade"]["gates"]
            current.unlink()
            snapshot.unlink()
            keep = {}
            for n in range(1, 8):
                for suffix in ("", ".bak"):
                    name = user / f"hangar-v{n}.json{suffix}"
                    keep[name] = json.dumps(old).encode()
            keep[user / "hangar-v1.cfg"] = b"[flight]\nmusic=false\ndifficulty=3\n"
            for name, data in keep.items():
                name.write_bytes(data)
            fresh = start()
            self.assertEqual(fresh["scrap"], 0)
            self.assertEqual(sum(bool(x) for x in fresh["cargo"]), 1)
            self.assertEqual(fresh["arcade"]["gates"], {})
            self.assertFalse(fresh["arcade"]["started"])
            self.assertEqual(fresh["arcade"]["escort"], -1)
            self.assertEqual(fresh["arcade"]["taken"], [])

            fresh["arcade"].update(started=True, visited=3, escort=0, gates={"0": True})
            fresh["scrap"] = 215
            current.write_text(json.dumps(fresh))
            self.assertEqual(start(), fresh)
            self.assertEqual(json.loads(snapshot.read_text()), fresh)
            current.write_bytes(b"interrupted write")
            self.assertEqual(start(), fresh)
            corrupt = list(user.glob("explore-v1.json.corrupt-*"))
            self.assertEqual(len(corrupt), 1)
            self.assertEqual(corrupt[0].read_bytes(), b"interrupted write")
            for name, data in keep.items():
                self.assertEqual(name.read_bytes(), data)


if __name__ == "__main__":
    unittest.main()
