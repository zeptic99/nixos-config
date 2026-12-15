#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
import urllib.request


def github_get_json(url: str):
    headers = {"User-Agent": "nixos-custom-pkg-updater"}
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=20) as resp:
        return json.load(resp)


def update_nix_file(name: str, nix_file: str, latest_ver: str, latest_url: str) -> bool:
    with open(nix_file, "r", encoding="utf-8") as f:
        text = f.read()

    m_ver = re.search(r'version\s*=\s*"([^"]+)"\s*;', text)
    current_ver = m_ver.group(1) if m_ver else ""

    if latest_ver == current_ver:
        print(f"{name} is already up to date ({current_ver}).")
        return False

    print(f"Updating {name}: {current_ver} -> {latest_ver}")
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
    assert n1 == 1 and n2 == 1 and n3 == 1, f"Failed to update version/url/hash in {nix_file}"

    with open(nix_file, "w", encoding="utf-8") as f:
        f.write(text)

    print(f"Updated {nix_file} -> {latest_ver} ({latest_hash})")
    return True


def resolve_proton_cachyos():
    releases = github_get_json(
        "https://api.github.com/repos/CachyOS/proton-cachyos/releases?per_page=10"
    )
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
            ver = rel["tag_name"].removeprefix("cachyos-")
            return ver, match["browser_download_url"]
    raise SystemExit("ERROR: Could not find a Proton-CachyOS SLR tarball on GitHub.")


def resolve_bzminer():
    releases = github_get_json(
        "https://api.github.com/repos/bzminer/bzminer/releases?per_page=10"
    )
    candidates = [r for r in releases if not r.get("draft") and not r.get("prerelease")]
    if not candidates:
        candidates = [r for r in releases if not r.get("draft")]
    for rel in candidates:
        match = next(
            (a for a in rel.get("assets", []) if a["name"].endswith("_linux.tar.gz")),
            None,
        )
        if match:
            ver = rel["tag_name"].lstrip("v")
            return ver, match["browser_download_url"]
    raise SystemExit("ERROR: Could not find a BzMiner Linux tarball on GitHub.")


def main():
    repo_dir = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser("~/nixos-config")

    pc_ver, pc_url = resolve_proton_cachyos()
    update_nix_file(
        "proton-cachyos",
        os.path.join(repo_dir, "pkgs", "proton-cachyos.nix"),
        pc_ver,
        pc_url,
    )

    bz_ver, bz_url = resolve_bzminer()
    update_nix_file(
        "bzminer",
        os.path.join(repo_dir, "pkgs", "bzminer.nix"),
        bz_ver,
        bz_url,
    )


if __name__ == "__main__":
    main()
