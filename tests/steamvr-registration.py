import importlib.util
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
helper_path = Path(sys.argv.pop(1))
spec = importlib.util.spec_from_file_location("registration", helper_path)
registration = importlib.util.module_from_spec(spec)
spec.loader.exec_module(registration)


class RegistrationTest(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.home = Path(self.temporary.name)
        self.steam = self.home / "Steam config"
        self.steam.mkdir()
        self.data = self.home / "data/OpenVRWalkInPlace"
        self.backups = self.home / "Backups/OpenVRWalkInPlace"
        self.registry = self.home / "openvr/openvrpaths.vrpath"
        self.registry.parent.mkdir()
        self.registry.write_text(json.dumps({"config": [str(self.steam)]}))
        executable = self.home / "launcher"
        executable.write_text("#!/bin/sh\nexit 0\n")
        executable.chmod(0o700)
        self.source = self.home / "source.vrmanifest"
        self.source.write_text(json.dumps({"applications": [{
            "app_key": "pottedmeat7.VRWalkInPlace",
            "binary_path_linux": str(executable),
            "is_dashboard_overlay": True,
        }]}))
        self.other = self.home / "other.vrmanifest"
        self.other.write_text(json.dumps({"applications": [{"app_key": "steam.app.546560"}]}))
        self.old_manifest = self.home / "old.vrmanifest"
        self.old_manifest.write_text(self.source.read_text())
        self.app_registry = self.steam / "appconfig.json"
        self.app_registry.write_text(json.dumps({
            "manifest_paths": [str(self.other), str(self.old_manifest)], "keep": "unchanged"}))
        self.configs = self.steam / "vrappconfig"
        self.configs.mkdir()
        self.legacy = self.configs / "pottedmeat7.VRWalkInPlace.vrappconfig"
        self.legacy.write_text(json.dumps({"autolaunch": True, "last_launch_time": "17"}))
        self.canonical = self.configs / "pottedmeat7.vrwalkinplace.vrappconfig"
        self.running = patch.object(registration, "steamvr_running", return_value=False)
        self.running.start()
        self.addCleanup(self.running.stop)

    def apply(self, **kwargs):
        return registration.register(self.source, self.registry, self.data, self.backups, **kwargs)

    def test_normalizes_case_and_preserves_other_apps(self):
        self.assertTrue(self.apply())
        manifest = json.loads((self.data / "manifest.vrmanifest").read_text())
        self.assertEqual(manifest["applications"][0]["app_key"], registration.APP_KEY)
        self.assertEqual(manifest["applications"][0]["arguments"], "-desktop")
        settings = json.loads(self.canonical.read_text())
        self.assertTrue(settings["autolaunch"])
        self.assertEqual(settings["last_launch_time"], "17")
        self.assertFalse(self.legacy.exists())
        self.assertTrue(list(self.backups.rglob(self.legacy.name)))
        apps = json.loads(self.app_registry.read_text())
        self.assertEqual(apps["keep"], "unchanged")
        self.assertEqual(apps["manifest_paths"], [str(self.other), str(self.data / "manifest.vrmanifest")])
        self.assertEqual(json.loads(self.other.read_text())["applications"][0]["app_key"], "steam.app.546560")
        self.assertFalse(self.apply())
        self.assertEqual(len(list(self.backups.iterdir())), 1)

    def test_running_steamvr_blocks_changes_not_unchanged_reapply(self):
        self.apply()
        with patch.object(registration, "steamvr_running", return_value=True):
            self.assertFalse(self.apply())
            with self.assertRaisesRegex(ValueError, "Close SteamVR"):
                self.apply(auto_start=False)
        self.assertTrue(json.loads(self.canonical.read_text())["autolaunch"])

    def test_explicit_disabled_autostart_and_vr_mode(self):
        self.apply(auto_start=False, desktop=False)
        self.assertFalse(json.loads(self.canonical.read_text())["autolaunch"])
        manifest = json.loads((self.data / "manifest.vrmanifest").read_text())
        self.assertNotIn("arguments", manifest["applications"][0])

    def test_missing_registry_can_defer_without_writes(self):
        missing = self.home / "not initialized"
        self.assertFalse(registration.register(self.source, missing, self.data, self.backups, allow_missing=True))
        self.assertFalse(self.data.exists())
        self.assertFalse(self.backups.exists())

    def test_shared_manifest_is_not_removed(self):
        self.old_manifest.write_text(json.dumps({"applications": [
            {"app_key": registration.APP_KEY}, {"app_key": "other.app"}]}))
        before = self.app_registry.read_bytes()
        with self.assertRaisesRegex(ValueError, "shares a manifest"):
            self.apply()
        self.assertEqual(before, self.app_registry.read_bytes())
        self.assertFalse(self.backups.exists())


if __name__ == "__main__":
    unittest.main()
