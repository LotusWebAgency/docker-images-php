"""ci/await-digest.sh against a stub regctl: what it polls through and what ends it."""
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "await-digest.sh")
WANT = "sha256:" + "1" * 64
OTHER = "sha256:" + "2" * 64
MISSING = "failed to request manifest head r.io/x:y: request failed: not found [http 404]"

# Plays STUB_PLAN's entries ("|"-separated) in order, then repeats the last: a
# digest is printed, anything else is an error on stderr.
STUB = r"""#!/usr/bin/env bash
n=$(( $(cat "$STUB_COUNT" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$STUB_COUNT"
IFS='|' read -ra plan <<<"$STUB_PLAN"
i=$(( n - 1 )); [ "$i" -lt "${#plan[@]}" ] || i=$(( ${#plan[@]} - 1 ))
case "${plan[$i]}" in
  sha256:*) echo "${plan[$i]}" ;;
  *) echo "${plan[$i]}" >&2; exit 1 ;;
esac
"""


class AwaitDigestTest(unittest.TestCase):
    def run_await(self, *plan):
        with tempfile.TemporaryDirectory() as tmp:
            for name, body in (("regctl", STUB), ("sleep", '#!/usr/bin/env bash\necho "$1" >> "$STUB_SLEEPS"\n')):
                with open(os.path.join(tmp, name), "w") as f:
                    f.write(body)
                os.chmod(os.path.join(tmp, name), 0o755)
            env = dict(os.environ, STUB_PLAN="|".join(plan), STUB_COUNT=os.path.join(tmp, "count"),
                       STUB_SLEEPS=os.path.join(tmp, "sleeps"), REGCTL=os.path.join(tmp, "regctl"),
                       RETRY_DELAYS="0", PATH=tmp + os.pathsep + os.environ["PATH"])
            env.pop("AWAIT_DELAYS", None)
            proc = subprocess.run([SCRIPT, "r.io/x:y", WANT], env=env, capture_output=True, text=True, timeout=60)
            with open(os.path.join(tmp, "count")) as f:
                calls = int(f.read())
            with open(os.path.join(tmp, "sleeps")) as f:
                sleeps = f.read().split()
            return proc, calls, sleeps

    def test_already_there(self):
        proc, calls, sleeps = self.run_await(WANT)
        self.assertEqual((proc.returncode, calls, sleeps), (0, 1, ["0"]), proc.stderr)

    def test_polls_through_404_and_a_stale_digest(self):
        proc, calls, sleeps = self.run_await(MISSING, OTHER, WANT)
        self.assertEqual((proc.returncode, calls, sleeps), (0, 3, ["0", "2", "5"]), proc.stderr)

    def test_gives_up_on_a_lasting_404(self):
        proc, calls, sleeps = self.run_await(MISSING)
        self.assertEqual((proc.returncode, calls, sleeps), (1, 6, ["0", "2", "5", "10", "20", "30"]))
        self.assertIn("does not exist", proc.stderr)

    def test_gives_up_on_a_lasting_mismatch(self):
        proc, calls, _ = self.run_await(OTHER)
        self.assertEqual((proc.returncode, calls), (1, 6))
        self.assertIn(OTHER, proc.stderr)

    def test_a_refused_read_ends_at_once(self):
        for status in (401, 403):
            with self.subTest(status=status):
                proc, calls, _ = self.run_await(f"request failed [http {status}]", WANT)
                self.assertEqual((proc.returncode, calls), (1, 1))
                self.assertIn(f"[http {status}]", proc.stderr)


if __name__ == "__main__":
    unittest.main()
