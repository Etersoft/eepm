"""Run with python3 ci/test_summary.py. No network or package manager required."""

import subprocess
import sys
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET


class SummaryTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        for system, image in (("ALTLinux-p11", "alt:p11"), ("ALTLinux-Sisyphus", "alt:sisyphus")):
            directory = self.root / "epm-results" / system
            directory.mkdir(parents=True)
            (directory / "image").write_text(image)
            (directory / "epm-logs").mkdir()
            (directory / "epm-logs/one.log").touch()

    def summary(self, *args, complete):
        cmd = [sys.executable, Path(__file__).with_name("summary.py").resolve(),
               "alt:p11 alt:sisyphus", *args]
        result = subprocess.run(cmd, cwd=self.root, capture_output=True, text=True)
        report = ET.parse(self.root / "summary.xml")
        self.assertEqual(result.returncode, 0 if complete else 1, result.stdout + result.stderr)
        return report

    def test_partial_installations(self):
        report = self.summary("one", "two", complete=False)
        self.assertEqual(len(report.findall(".//testcase[@name='two']/failure")), 2)

    def test_missing_system(self):
        (self.root / "epm-results/ALTLinux-p11").rename(self.root / "absent")
        report = self.summary("one", complete=False)
        self.assertIsNotNone(report.find(".//testcase[@name='System coverage']/failure"))

    def test_wrong_image_with_same_count(self):
        (self.root / "epm-results/ALTLinux-p11/image").write_text("alt:p10")
        self.summary("one", complete=False)

    def test_install_failure_is_a_result(self):
        system = self.root / "epm-results/ALTLinux-p11"
        (system / "epm-errors").mkdir()
        (system / "epm-logs/one.log").rename(system / "epm-errors/one.log")
        report = self.summary("one", complete=True)
        self.assertEqual(len(report.findall(".//failure")), 1)

    def test_missing_download(self):
        report = self.summary("--download", "one", complete=False)
        self.assertIsNotNone(report.find("./testsuite[@name='Download (p11)']/testcase/failure"))

    def test_failed_download_skips_installations(self):
        (self.root / "ipfs/errors").mkdir(parents=True)
        (self.root / "ipfs/errors/two-download.log").touch()
        (self.root / "ipfs/failed").write_text("two\n")
        report = self.summary("--download", "two", complete=True)
        self.assertEqual(len(report.findall(".//skipped")), 2)


if __name__ == "__main__":
    unittest.main()
