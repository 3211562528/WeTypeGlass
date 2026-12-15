import contextlib
import io
import os
from pathlib import Path
import plistlib
import runpy
import sys
import tempfile
import unittest
from unittest.mock import patch

root = Path(__file__).resolve().parents[1]
cli = runpy.run_path(str(root / "glass"))["main"].__globals__
import transaction as tx


class InstallerTests(unittest.TestCase):
    def test_wrong_version_rejected_before_signing(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "WeType.app"
            (bundle / "Contents").mkdir(parents=True)
            (bundle / "Contents/Info.plist").write_bytes(
                plistlib.dumps(
                    dict(
                        CFBundleIdentifier="com.tencent.inputmethod.wetype",
                        CFBundleShortVersionString="3.0.3",
                        CFBundleVersion="698",
                    )
                )
            )
            with self.assertRaisesRegex(SystemExit, "版本"):
                tx.verify(bundle)

    def test_invalid_signature_stops_before_digest(self):
        with tempfile.TemporaryDirectory() as tmp:
            bundle = Path(tmp) / "WeType.app"
            (bundle / "Contents").mkdir(parents=True)
            (bundle / "Contents/Info.plist").write_bytes(
                plistlib.dumps(
                    dict(
                        CFBundleIdentifier="com.tencent.inputmethod.wetype",
                        CFBundleShortVersionString="3.0.3",
                        CFBundleVersion="697",
                    )
                )
            )
            with self.assertRaises(tx.subprocess.CalledProcessError):
                tx.verify(bundle)

    def test_no_path_injection(self):
        with self.assertRaises(SystemExit):
            tx.slot(Path("/Library"), "../escape")

    def test_unsupported_identity(self):
        with (
            patch.dict(cli, run=lambda *cmd: "0 valid identities found"),
            patch.dict(os.environ, WETYPE_IDENTITY=""),
        ):
            with self.assertRaises(SystemExit):
                cli["identity"]()

    def test_repeat_and_unknown(self):
        def forbidden(*args):
            self.fail("unexpected installation")

        with tempfile.TemporaryDirectory() as tmp:
            live = Path(tmp)
            lib = live / "Contents/Frameworks" / tx.LIB
            lib.parent.mkdir(parents=True)
            lib.touch()
            with (
                patch.dict(
                    cli,
                    LIVE=live,
                    verify=lambda p: "a" * 64,
                    owned=lambda d: True,
                    deploy=forbidden,
                ),
                patch.object(sys, "argv", ["glass", "apply"]),
                contextlib.redirect_stdout(io.StringIO()),
            ):
                cli["main"]()
                with (
                    patch.dict(cli, owned=lambda d: False),
                    self.assertRaises(SystemExit),
                ):
                    cli["main"]()
            with (
                patch.dict(
                    cli,
                    verify=lambda p: tx.original_hash,
                    original=lambda p: None,
                    deploy=forbidden,
                ),
                patch.object(sys, "argv", ["glass", "restore"]),
                contextlib.redirect_stdout(io.StringIO()),
            ):
                cli["main"]()

    def test_broken_postcheck_reverses_real_swap(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            key = "a" * 64
            target = folder / "current"
            target.mkdir()
            (target / "patched").touch()
            stock = tx.slot(folder, key) / "WeType.app"
            stock.mkdir(parents=True)
            (stock / "stock").touch()

            def read(path):
                if path == target and (path / "stock").exists():
                    return "invalid"
                return key if (path / "patched").exists() else tx.original_hash

            with (
                patch.object(tx, "original", lambda _: None),
                patch.object(tx, "verify", read),
                self.assertRaisesRegex(SystemExit, "交换后"),
            ):
                tx.transaction(target, folder, "restore", None, key, lambda: None)
            self.assertTrue((target / "patched").exists())
            self.assertTrue((stock / "stock").exists())


if __name__ == "__main__":
    unittest.main()
