#!/usr/bin/env python3
"""Pictures out of a job log: gh api repos/OWNER/REPO/actions/jobs/ID/logs | pictures.py FOLDER"""
import base64, re, sys
from pathlib import Path

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
name, parts = None, []


def store():
    if name:
        (out / (re.sub(r"[^A-Za-z0-9_-]", "_", name) + ".jpg")).write_bytes(base64.b64decode("".join(parts)))


for line in sys.stdin:
    line = re.sub(r"^\S+Z ", "", line.rstrip("\n"))
    if line.startswith("PICTURE"):
        store()
        name, parts = (line[8:] if line.startswith("PICTURE ") else None), []
    elif line.startswith("P:") and name:
        parts.append(line[2:])
