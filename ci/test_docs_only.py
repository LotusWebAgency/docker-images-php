"""ci/docs_only.py: which changes build nothing, and that ci.yml's paths-ignore says the same."""
import os
import re
import subprocess
import sys
import unittest
from pathlib import Path

import docs_only

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def workflow_paths_ignore():
    text = Path(ROOT, ".github", "workflows", "ci.yml").read_text(encoding="utf-8")
    block = re.search(r"^  push:\n(?:    .*\n)*?    paths-ignore:\n((?:      - .*\n)+)", text, re.M)
    assert block, "no paths-ignore under on.push in ci.yml"
    return [line.strip()[2:].strip().strip('"') for line in block.group(1).splitlines()]


def inputs_hash_paths():
    text = Path(ROOT, "scripts", "inputs-hash.sh").read_text(encoding="utf-8")
    return re.search(r"^PATHS=\((.*)\)$", text, re.M).group(1).split()


class IsDocs(unittest.TestCase):
    def test_documentation(self):
        for path in ("README.md", "DOCKERHUB.md", "SECURITY.md", "SUPPORT.md", "LICENSE", ".gitignore",
                     "renovate.json", "docs/release-status.md", "docs/img/a.png"):
            self.assertTrue(docs_only.is_docs(path), path)

    def test_not_documentation(self):
        for path in ("Dockerfile", "matrix.json", ".dockerignore", ".trivyignore", "deps/patches/README.md",
                     "php/pgo/NOTES.md", "tests/README.md", "vex/php.openvex.json", ".github/workflows/ci.yml",
                     "ci/docs_only.py", "scripts/inputs-hash.sh", "sub/LICENSE", "docsx/a.md", "README.md.bak"):
            self.assertFalse(docs_only.is_docs(path), path)

    def test_nothing_the_inputs_hash_reads(self):
        for root in inputs_hash_paths():
            probe = root if "." in root else f"{root}/README.md"
            self.assertFalse(docs_only.is_docs(probe), probe)


class DocsOnly(unittest.TestCase):
    def test_all_docs(self):
        self.assertTrue(docs_only.docs_only(["README.md", "docs/a.md"]))

    def test_one_other_file(self):
        self.assertFalse(docs_only.docs_only(["README.md", "php/ext.json"]))

    def test_empty(self):
        self.assertFalse(docs_only.docs_only([]))
        self.assertFalse(docs_only.docs_only(["", ""]))

    def test_cli(self):
        def run(text):
            return subprocess.run([sys.executable, os.path.join(HERE, "docs_only.py")], input=text,
                                  capture_output=True, text=True, check=True).stdout.strip()
        self.assertEqual(run("README.md\nLICENSE\n"), "true")
        self.assertEqual(run("README.md\nDockerfile\n"), "false")
        self.assertEqual(run(""), "false")


class WorkflowAgrees(unittest.TestCase):
    def test_paths_ignore_matches(self):
        patterns = workflow_paths_ignore()
        self.assertEqual(sorted(patterns), sorted(["*.md", "docs/**", "LICENSE", ".gitignore", "renovate.json"]))
        for pattern in patterns:
            probe = {"*.md": "README.md", "docs/**": "docs/x/y.txt"}.get(pattern, pattern)
            self.assertTrue(docs_only.is_docs(probe), pattern)


if __name__ == "__main__":
    unittest.main()
