"""ci/check-attestations.sh over a fake `docker buildx imagetools inspect`."""
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HERE = Path(__file__).resolve().parent
SPDX = "https://spdx.dev/Document"
SLSA = "https://slsa.dev/provenance/v1"
IMAGE = {"digest": "sha256:img", "platform": {"os": "linux", "architecture": "amd64"}}
ATTESTATION = {"digest": "sha256:att", "annotations": {"vnd.docker.reference.type": "attestation-manifest"}}


class CheckAttestationsTest(unittest.TestCase):
    def check(self, manifests, types):
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "index").write_text(json.dumps({"manifests": manifests}))
            Path(tmp, "att").write_text(json.dumps({"layers": [{"annotations": {"in-toto.io/predicate-type": t}} for t in types]}))
            Path(tmp, "docker").write_text(
                '#!/usr/bin/env bash\ncase "$4" in r.io/x@sha256:att) cat "$STUB/att" ;; r.io/x@sha256:idx) cat "$STUB/index" ;; *) exit 1 ;; esac\n')
            Path(tmp, "docker").chmod(0o755)
            env = dict(os.environ, PATH=tmp + os.pathsep + os.environ["PATH"], STUB=tmp, RETRY_DELAYS="0")
            return subprocess.run([str(HERE / "check-attestations.sh"), "r.io/x@sha256:idx"],
                                  env=env, capture_output=True, text=True, timeout=60)

    def test_both_present(self):
        done = self.check([IMAGE, ATTESTATION], [SPDX, SLSA])
        self.assertEqual(done.returncode, 0, done.stderr)

    def test_anything_missing_fails(self):
        for manifests, types in (([IMAGE, ATTESTATION], [SPDX]), ([IMAGE, ATTESTATION], [SLSA]), ([IMAGE], [])):
            with self.subTest(types=types):
                done = self.check(manifests, types)
                self.assertEqual(done.returncode, 1)
                self.assertIn("does not carry both", done.stderr)


if __name__ == "__main__":
    unittest.main()
