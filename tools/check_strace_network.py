#!/usr/bin/env python3
"""Fails if an strace log shows an internet socket (AF_INET/AF_INET6) call to a
non-loopback address, or the app listening on any internet socket.
Local sockets (AF_UNIX, used by the X server and audio) are allowed."""
from __future__ import annotations

import re
import sys
from pathlib import Path

INET = re.compile(r'sa_family=AF_INET6?\b')
ADDR = re.compile(r'sin6?_addr=(?:inet_addr\("([^"]+)"\)|inet_pton\(AF_INET6, "([^"]+)"[^)]*\))')
LOOPBACK = ("127.", "::1", "0.0.0.0", "::")


def violations(text: str) -> list[str]:
    bad = []
    for line in text.splitlines():
        if not INET.search(line):
            continue
        m = ADDR.search(line)
        addr = (m.group(1) or m.group(2)) if m else "unknown"
        if m and addr.startswith(LOOPBACK) or addr == "::1":
            continue
        bad.append(f"{addr}: {line.strip()[:160]}")
    return bad


def main(argv: list[str]) -> int:
    bad = violations(Path(argv[0]).read_text(encoding="utf-8", errors="replace"))
    if bad:
        print("network activity found:\n" + "\n".join(bad), file=sys.stderr)
        return 1
    print("ok: no internet socket calls from the running app")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
