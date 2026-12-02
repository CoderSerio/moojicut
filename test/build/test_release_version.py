"""Guard against stale release-version defaults and silent mislabeling."""

import contextlib
from pathlib import Path
import io
import re
import sys
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import desktop
import native


class ReleaseVersionTest(unittest.TestCase):
    def test_no_stale_alpha_16_default_remains(self):
        for relative in ("Makefile", "scripts/desktop.py", "scripts/native.py"):
            self.assertNotIn("alpha.16", (ROOT / relative).read_text(encoding="utf-8"), relative)

    def test_project_version_is_read_from_moon_mod(self):
        version = desktop.project_version()
        self.assertRegex(version, r"^[0-9]+\.[0-9]+\.[0-9]+$")
        manifest = (ROOT / "moon.mod").read_text(encoding="utf-8")
        self.assertRegex(manifest, r'(?m)^version\s*=\s*"' + re.escape(version) + r'"\s*$')

    def _assert_release_requires_explicit_version(self, module):
        stderr = io.StringIO()
        argv = [module.__name__ + ".py", "release"]
        with patch.object(sys, "argv", argv), contextlib.redirect_stderr(stderr), self.assertRaises(SystemExit):
            module.main()
        self.assertIn("--release-version", stderr.getvalue())

    def test_desktop_release_requires_an_explicit_version(self):
        self._assert_release_requires_explicit_version(desktop)

    def test_native_release_requires_an_explicit_version(self):
        self._assert_release_requires_explicit_version(native)


if __name__ == "__main__":
    unittest.main()
