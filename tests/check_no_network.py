#!/usr/bin/env python3
"""Fails if app or native source uses a networking API (KAT-003 s2, s13).

Scans GDScript, scenes, resources and native plugin sources. The pinned
GdUnit4 test addon is excluded because it is never shipped (export_presets
excludes it). Exit code 1 lists every hit as path:line: token.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Godot networking classes and singletons, plus OS calls that open URLs.
GODOT_TOKENS = [
    "HTTPRequest", "HTTPClient", "StreamPeerTCP", "StreamPeerTLS", "TCPServer",
    "PacketPeerUDP", "UDPServer", "PacketPeerDTLS", "DTLSServer",
    "WebSocketPeer", "WebSocketMultiplayerPeer", "WebRTCPeerConnection",
    "WebRTCMultiplayerPeer", "WebRTCDataChannel", "ENetConnection",
    "ENetMultiplayerPeer", "ENetPacketPeer", "MultiplayerAPI",
    "MultiplayerSpawner", "MultiplayerSynchronizer", "SceneMultiplayer",
    "UPNP", "UPNPDevice", "IP.resolve_hostname", "JavaScriptBridge",
    "OS.shell_open", "OS.shell_show_in_file_manager",
]
# Native networking APIs that plugins must never use.
NATIVE_TOKENS = [
    "URLSession", "NSURLConnection", "NWConnection", "CFNetwork", "WKWebView",
    "HttpURLConnection", "HttpsURLConnection", "OkHttp", "java.net.Socket",
    "java.net.URL", "android.net.ConnectivityManager", "WebView",
]

SCAN = {
    ROOT / "app": ({".gd", ".tscn", ".tres", ".godot", ".cfg"}, GODOT_TOKENS),
    ROOT / "native": ({".swift", ".m", ".mm", ".h", ".kt", ".java", ".cpp"}, NATIVE_TOKENS),
}
EXCLUDE_PARTS = {"addons", ".godot", "reports", "build"}


def scan(root: Path, suffixes: set[str], tokens: list[str]) -> list[str]:
    hits: list[str] = []
    if not root.exists():
        return hits
    pattern = re.compile(r"\b(" + "|".join(re.escape(t) for t in tokens) + r")\b")
    for path in sorted(root.rglob("*")):
        if not path.is_file() or path.suffix not in suffixes:
            continue
        if EXCLUDE_PARTS.intersection(path.relative_to(root).parts):
            continue
        for number, line in enumerate(path.read_text(encoding="utf-8", errors="replace").splitlines(), 1):
            for match in pattern.finditer(line):
                hits.append(f"{path.relative_to(ROOT)}:{number}: {match.group(1)}")
    return hits


def main() -> int:
    hits: list[str] = []
    for root, (suffixes, tokens) in SCAN.items():
        hits += scan(root, suffixes, tokens)
    if hits:
        print("FAIL: networking APIs found (KaToonT makes no network requests):")
        print("\n".join(hits))
        return 1
    print("ok: no networking APIs in app or native sources")
    return 0


if __name__ == "__main__":
    sys.exit(main())
