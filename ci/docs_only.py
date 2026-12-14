#!/usr/bin/env python3
"""Tell whether a change touches only documentation, which no image is built from.

    git diff --name-only --no-renames A B | python3 ci/docs_only.py   # prints true or false

Reads one path per line from stdin and prints `true` when there is at least one and every one is
documentation: a top-level *.md, anything under docs/, LICENSE, .gitignore or renovate.json. An
empty list is `false`. None of these is in scripts/inputs-hash.sh's paths or in the build context
(.dockerignore), so a change to them cannot change an image. A *.md below the top level (for
example deps/patches/README.md) is in the build context and does not count.

The list is the `on.push.paths-ignore` of .github/workflows/ci.yml; ci/test_docs_only.py checks that
the two agree.
"""
import sys

NAMES = frozenset({"LICENSE", ".gitignore", "renovate.json"})
DOCS_DIR = "docs/"
MARKDOWN = ".md"


def is_docs(path):
    if path.startswith(DOCS_DIR):
        return True
    return "/" not in path and (path in NAMES or path.endswith(MARKDOWN))


def docs_only(paths):
    paths = [p for p in paths if p]
    return bool(paths) and all(is_docs(p) for p in paths)


def main():
    print("true" if docs_only(line.rstrip("\n") for line in sys.stdin) else "false")


if __name__ == "__main__":
    main()

