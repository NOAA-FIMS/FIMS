#!/usr/bin/env python3
"""Materialize pinned Grant source plus the reviewed native integration patch.

Run from the repository root. Writes only to a new output directory; never checks
out, stages or merges the user's working tree. Requires the pinned Git object.
"""
import io
from pathlib import Path
import subprocess
import sys
import tarfile

REVISION = "e83663a4448e7baac252a806592de9fd415c8040"

def main():
    if len(sys.argv) != 2:
        raise SystemExit("usage: python3 inst/rtmb/integration/prepare-grant-native.py NEW_OUTPUT_DIRECTORY")
    destination = Path(sys.argv[1]).resolve()
    if destination.exists():
        raise SystemExit("Output must be a new directory; existing contents will not be overwritten")
    patch = Path(__file__).resolve().with_name("grant-native-scientific-contract.patch")
    archive = subprocess.check_output(["git", "archive", REVISION])
    destination.mkdir(parents=True)
    with tarfile.open(fileobj=io.BytesIO(archive)) as source:
        for member in source.getmembers():
            target = (destination / member.name).resolve()
            if not target.is_relative_to(destination) or member.issym() or member.islnk():
                raise SystemExit("Refusing archive link or path outside output directory")
        source.extractall(destination)
    # Git's patch reader preserves the generated distribution-catalogue binary.
    subprocess.run(["git", "apply", "--check", str(patch)], cwd=destination, check=True)
    subprocess.run(["git", "apply", str(patch)], cwd=destination, check=True)
    (destination / "SCIENTIFIC_INTEGRATION_BASE").write_text(REVISION + "\n")
    print(destination)

if __name__ == "__main__":
    main()
