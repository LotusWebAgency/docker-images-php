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
    def check(self, manifests, types, missing=0, error="not found"):
        """Run the script; the first `missing` inspects fail with `error`. Returns (process, sleeps)."""
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "index").write_text(json.dumps({"manifests": manifests}))
            Path(tmp, "att").write_text(json.dumps({"layers": [{"annotations": {"in-toto.io/predicate-type": t}} for t in types]}))
            Path(tmp, "docker").write_text(
                '#!/usr/bin/env bash\n'
                'n=$(( $(cat "$STUB/count" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB/count"\n'
                'if [ "$n" -le "$MISSING" ]; then echo "ERROR: $4: $ERROR" >&2; exit 1; fi\n'
                'case "$4" in r.io/x@sha256:att) cat "$STUB/att" ;; r.io/x@sha256:idx) cat "$STUB/index" ;; *) exit 1 ;; esac\n')
            Path(tmp, "sleeps").touch()
            Path(tmp, "sleep").write_text('#!/usr/bin/env bash\necho "$1" >> "$STUB/sleeps"\n')
            for name in ("docker", "sleep"):
                Path(tmp, name).chmod(0o755)
            env = dict(os.environ, PATH=tmp + os.pathsep + os.environ["PATH"], STUB=tmp, RETRY_DELAYS="0",
                       MISSING=str(missing), ERROR=error)
            env.pop("AWAIT_DELAYS", None)
            done = subprocess.run([str(HERE / "check-attestations.sh"), "r.io/x@sha256:idx"],
                                  env=env, capture_output=True, text=True, timeout=60)
            return done, Path(tmp, "sleeps").read_text().split()

    def test_an_index_not_found_right_after_the_push_is_polled(self):
        done, sleeps = self.check([IMAGE, ATTESTATION], [SPDX, SLSA], missing=2)
        self.assertEqual((done.returncode, sleeps), (0, ["0", "2", "5", "0"]), done.stderr)

    def test_a_lasting_not_found_gives_up(self):
        done, sleeps = self.check([IMAGE, ATTESTATION], [SPDX, SLSA], missing=99)
        self.assertEqual((done.returncode, sleeps), (1, ["0", "2", "5", "10", "20", "30"]), done.stderr)
        self.assertIn("still not found", done.stderr)

    def test_any_other_failure_ends_at_once(self):
        done, sleeps = self.check([IMAGE, ATTESTATION], [SPDX, SLSA], missing=99, error="denied")
        self.assertEqual((done.returncode, sleeps), (1, ["0"]), done.stderr)
        self.assertIn("denied", done.stderr)

    def test_both_present(self):
        done, _ = self.check([IMAGE, ATTESTATION], [SPDX, SLSA])
        self.assertEqual(done.returncode, 0, done.stderr)

    def test_anything_missing_fails(self):
        for manifests, types in (([IMAGE, ATTESTATION], [SPDX]), ([IMAGE, ATTESTATION], [SLSA]), ([IMAGE], [])):
            with self.subTest(types=types):
                done, _ = self.check(manifests, types)
                self.assertEqual(done.returncode, 1)
                self.assertIn("does not carry both", done.stderr)


if __name__ == "__main__":
    unittest.main()
