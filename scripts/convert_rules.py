#!/usr/bin/env python3
"""Convert netmirror-desktop adblock rules to WebKit Content Blocker JSON.

Reads BLOCK_HOSTS, BLOCK_PATTERNS, MEDIA_ALLOW from nmweb.py and UBO_HOSTS
from ubo_hosts_data.py, filters unsafe bare TLDs/invalid host tokens, and
writes Resources/adblock_rules.json with explicit allowlist rules at the end.
"""

import ast
import json
import os
import re
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.dirname(SCRIPT_DIR)
WORKSPACE_ROOT = os.path.dirname(PROJECT_ROOT)
DESKTOP_APP = os.path.join(WORKSPACE_ROOT, "netmirror-desktop", "windows", "app")
OUT_PATH = os.path.join(PROJECT_ROOT, "Resources", "adblock_rules.json")

DOMAIN_RE = re.compile(r"^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$")
IPV4_RE = re.compile(r"^\d{1,3}(?:\.\d{1,3}){3}$")

# Safety allowlist so we never accidentally break media CDNs or core site
MEDIA_ALLOW = [
    "net11.cc",
    "net89.cc",
    "imgcdn.kim",
    "freecdn4.top",
    "jwpcdn.com",
    "jwpltx.com",
    "jwplayer.com",
]

# Extra hosts from nmweb.py BLOCK_HOSTS
CORE_BLOCK_HOSTS = [
    "whos.amung.us", "histats.com", "i0.wp.com", "statcounter.com",
    "c.statcounter.com", "hotjar.com", "clarity.ms",
    "monetag.com", "publishers.monetag.com", "propellerads.com",
    "adsterra.com", "popads.net", "popcash.net", "oadz.com",
    "adservice.google.com", "googleadservices.com",
    "googlesyndication.com", "doubleclick.net", "adnxs.com", "pubmatic.com",
    "rubiconproject.com", "criteo.com", "outbrain.com", "taboola.com",
    "amazon-adsystem.com", "cdn.ampproject.org",
    "refpa.com", "refpa.top", "referair.com", "refpa32010.com",
    "go.bestgames.com", "bestgames.com", "slots.guru",
    "mobidetects.store",
]

# WebKit regex subset patterns matching nmweb.py BLOCK_PATTERNS
PATTERN_FILTERS = [
    r"^https?://([a-z0-9-]+\.)?refpa[a-z0-9]*\.(com|top|xyz|org|net)(/|$)",
    r"^https?://(go|click|track|trk|redirect|rd)\.bestgames\.com(/|$)",
]


def load_ubo_hosts(path):
    with open(path, "r", encoding="utf-8") as f:
        src = f.read()
    tree = ast.parse(src, filename=path)
    for node in tree.body:
        if isinstance(node, ast.Assign):
            for target in node.targets:
                if isinstance(target, ast.Name) and target.id == "UBO_HOSTS":
                    return list(ast.literal_eval(node.value))
    return []


def is_allowed(host):
    for a in MEDIA_ALLOW:
        if host == a or host.endswith("." + a):
            return True
    return False


def main():
    ubo_path = os.path.join(DESKTOP_APP, "ubo_hosts_data.py")
    if len(sys.argv) > 1:
        ubo_path = sys.argv[1]

    raw_hosts = list(CORE_BLOCK_HOSTS)
    if os.path.exists(ubo_path):
        raw_hosts.extend(load_ubo_hosts(ubo_path))
    else:
        print(f"[!] ubo_hosts_data.py not found at {ubo_path}; using CORE_BLOCK_HOSTS only")

    seen = set()
    clean_hosts = []
    skipped = 0
    for h in raw_hosts:
        host = str(h).strip().lower().strip(".")
        if not host or host in seen:
            continue
        # Skip bare TLDs (e.g. 'com', 'cc', 'dev') or malformed entries
        if not (DOMAIN_RE.match(host) or IPV4_RE.match(host)):
            skipped += 1
            continue
        if is_allowed(host):
            skipped += 1
            continue
        seen.add(host)
        clean_hosts.append(host)

    rules = []
    # Host block rules (WebKit regex syntax — no non-capturing groups)
    for host in clean_hosts:
        escaped = re.escape(host)
        if IPV4_RE.match(host):
            filt = f"^https?://{escaped}(:|/|$)"
        else:
            filt = f"^https?://([a-z0-9-]+\\.)?{escaped}(:|/|$)"
        rules.append({
            "trigger": {
                "url-filter": filt,
                "load-type": ["third-party"],
            },
            "action": {"type": "block"},
        })

    # Rotating popunder / redirect pattern rules (block first- or third-party)
    for pat in PATTERN_FILTERS:
        rules.append({
            "trigger": {"url-filter": pat},
            "action": {"type": "block"},
        })

    # Explicit allowlist rules (later rules win in WebKit Content Blockers)
    for allow in MEDIA_ALLOW:
        escaped = re.escape(allow)
        rules.append({
            "trigger": {
                "url-filter": f"^https?://([a-z0-9-]+\\.)?{escaped}(:|/|$)",
            },
            "action": {"type": "ignore-previous-rules"},
        })

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        json.dump(rules, f, separators=(",", ":"))

    print(f"Wrote {len(rules)} WebKit rules ({len(clean_hosts)} hosts, {skipped} skipped) -> {OUT_PATH}")


if __name__ == "__main__":
    main()
