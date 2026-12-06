#!/usr/bin/env python3
import json
import re
import subprocess
import sys
import urllib.request

nix_file = sys.argv[1]
with open(nix_file, "r", encoding="utf-8") as f:
    text = f.read()

m_ver = re.search(r'version\s*=\s*"([^"]+)"\s*;', text)
current_ver = m_ver.group(1) if m_ver else ""

req = urllib.request.Request(
    "https://api.github.com/repos/CachyOS/proton-cachyos/releases?per_page=10",
    headers={"User-Agent": "nixos-proton-cachyos-updater"},
)
with urllib.request.urlopen(req, timeout=20) as resp:
    releases = json.load(resp)

latest_ver = latest_url = None
for rel in releases:
    if rel.get("draft"):
        continue
    assets = rel.get("assets", [])
    match = next(
        (a for a in assets if a["name"].endswith("-slr-x86_64_v3.tar.xz")),
        None,
    ) or next(
        (a for a in assets if a["name"].endswith("-slr-x86_64.tar.xz")),
        None,
    )
    if match:
        latest_ver = rel["tag_name"].removeprefix("cachyos-")
        latest_url = match["browser_download_url"]
        break

if not latest_ver:
    raise SystemExit("ERROR: Could not find a Proton-CachyOS SLR tarball on GitHub.")

if latest_ver == current_ver:
    print(f"proton-cachyos is already up to date ({current_ver}).")
    raise SystemExit(0)

print(f"Updating proton-cachyos: {current_ver} -> {latest_ver}")
prefetch = subprocess.check_output(
    ["nix", "store", "prefetch-file", "--json", latest_url],
    text=True,
)
latest_hash = json.loads(prefetch)["hash"]

text, n1 = re.subn(
    r'(version\s*=\s*)"[^"]+"(\s*;)',
    lambda m: f'{m.group(1)}"{latest_ver}"{m.group(2)}',
    text,
    count=1,
)
text, n2 = re.subn(
    r'(url\s*=\s*)"[^"]+"(\s*;)',
    lambda m: f'{m.group(1)}"{latest_url}"{m.group(2)}',
    text,
    count=1,
)
text, n3 = re.subn(
    r'(hash\s*=\s*)"[^"]+"(\s*;)',
    lambda m: f'{m.group(1)}"{latest_hash}"{m.group(2)}',
    text,
    count=1,
)
assert n1 == 1 and n2 == 1 and n3 == 1, "Failed to update version/url/hash in pkgs/proton-cachyos.nix"

with open(nix_file, "w", encoding="utf-8") as f:
    f.write(text)

print(f"Updated {nix_file} -> {latest_ver} ({latest_hash})")
