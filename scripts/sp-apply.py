#!/usr/bin/env python3
import datetime
import json
import pathlib
import re
import subprocess
import sys
import urllib.error
import urllib.request

BASE_URL = "http://127.0.0.1:3876"
TOKEN_FILE = pathlib.Path.home() / ".config/sp-bridge/token"
BACKUP_DIR = pathlib.Path.home() / ".local/share/sp-bridge/backups"
FENCE = "`" * 3


def api(method, path, payload=None):
    headers = {"Content-Type": "application/json"}
    if TOKEN_FILE.exists():
        token = TOKEN_FILE.read_text().strip()
        if token:
            headers["Authorization"] = f"Bearer {token}"
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(f"{BASE_URL}{path}", data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            raw = resp.read().decode("utf-8")
            if not raw:
                return None
            parsed = json.loads(raw)
            if isinstance(parsed, dict) and "ok" in parsed and "data" in parsed:
                return parsed["data"]
            return parsed
    except urllib.error.HTTPError as e:
        sys.exit(f"API HTTP {e.code} on {method} {path}: {e.read().decode('utf-8', errors='replace')}")
    except urllib.error.URLError as e:
        sys.exit(f"Cannot reach Super Productivity at {BASE_URL} ({e.reason}). Is the app open?")


def extract_json(raw_text):
    pattern = re.compile(rf"{FENCE}(?:json)?\s*(\{{.*?\}})\s*{FENCE}", re.DOTALL)
    match = pattern.search(raw_text)
    if match:
        blob = match.group(1)
    else:
        start = raw_text.find("{")
        end = raw_text.rfind("}")
        if start == -1 or end == -1 or end < start:
            sys.exit("Could not find a valid JSON object in clipboard.")
        blob = raw_text[start : end + 1]
    try:
        return json.loads(blob)
    except json.JSONDecodeError as e:
        sys.exit(f"Failed to parse JSON from clipboard: {e}")


def sanitize_task(item, is_subtask=False, is_update=False):
    today_str = datetime.date.today().isoformat()
    tags = item.get("tagIds")
    if isinstance(tags, list) and "TODAY" in tags:
        remaining = [t for t in tags if t != "TODAY"]
        if not item.get("dueDay"):
            item["dueDay"] = today_str
        if remaining:
            item["tagIds"] = remaining
        else:
            item.pop("tagIds", None)
    if is_subtask:
        item.pop("projectId", None)
        item.pop("tagIds", None)
    if is_update:
        item.pop("parentId", None)


def main():
    try:
        raw = subprocess.check_output(["wl-paste", "-n"]).decode("utf-8")
    except subprocess.CalledProcessError:
        sys.exit("Clipboard is empty or wl-paste failed.")

    plan = extract_json(raw)
    adds = plan.get("add", [])
    updates = plan.get("update", [])
    deletes = plan.get("delete", [])

    if not (adds or updates or deletes):
        sys.exit("No add, update, or delete actions found in clipboard JSON.")

    projects = api("GET", "/projects") or []
    tasks = api("GET", "/tasks") or []
    try:
        tags = api("GET", "/tags") or []
    except SystemExit:
        tags = []

    proj_map = {p.get("id"): p.get("title", p.get("id")) for p in projects}
    task_map = {t.get("id"): t.get("title", "<untitled>") for t in tasks}
    subtask_ids = {t.get("id") for t in tasks if t.get("parentId")}

    for item in adds:
        sanitize_task(item, is_subtask=bool(item.get("parentId")))
        for sub in item.get("subtasks") or []:
            sanitize_task(sub, is_subtask=True)

    clean_updates = []
    for item in updates:
        tid = item.get("id")
        sanitize_task(item, is_subtask=(tid in subtask_ids), is_update=True)
        if any(k != "id" for k in item):
            clean_updates.append(item)
    updates = clean_updates

    print("\nPlanned changes:")
    for item in adds:
        due = f" | due: {item['dueDay']}" if item.get("dueDay") else ""
        if item.get("parentId"):
            parent_name = task_map.get(item["parentId"], item["parentId"])
            target = f"Subtask of: {parent_name}"
        else:
            target = f"Project: {proj_map.get(item.get('projectId'), 'Inbox/None')}"
        print(f"  + ADD:    {item.get('title')}  [{target}{due}]")
        for sub in item.get("subtasks") or []:
            sub_due = f" | due: {sub['dueDay']}" if sub.get("dueDay") else ""
            print(f"      ↳ SUBTASK: {sub.get('title')}{sub_due}")
    for item in updates:
        tid = item.get("id")
        changes = {k: v for k, v in item.items() if k != "id"}
        print(f"  ~ UPDATE: {task_map.get(tid, tid)} ({tid}) -> {changes}")
    for tid in deletes:
        print(f"  - DELETE: {task_map.get(tid, tid)} ({tid})")

    ans = input("\nApply these changes? [y/N]: ").strip().lower()
    if ans != "y":
        sys.exit("Aborted. No changes made.")

    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    backup_path = BACKUP_DIR / f"sp-backup-{ts}.json"
    backup_path.write_text(json.dumps({"projects": projects, "tags": tags, "tasks": tasks}, indent=2))
    print(f"Saved pre-write backup to {backup_path}")

    added_count = 0
    for item in adds:
        subtasks = item.pop("subtasks", None) or []
        created = api("POST", "/tasks", item)
        added_count += 1
        if subtasks:
            new_parent_id = None
            if isinstance(created, dict):
                new_parent_id = created.get("id") or (created.get("task") or {}).get("id")
            if not new_parent_id:
                sys.exit(f"Created parent '{item.get('title')}', but could not read its ID from response: {created}")
            for sub in subtasks:
                sub.pop("projectId", None)
                sub.pop("tagIds", None)
                sub.pop("subtasks", None)
                sub["parentId"] = new_parent_id
                api("POST", "/tasks", sub)
                added_count += 1

    for item in updates:
        tid = item["id"]
        patch = {k: v for k, v in item.items() if k != "id"}
        api("PATCH", f"/tasks/{tid}", patch)
    for tid in deletes:
        api("DELETE", f"/tasks/{tid}")

    print(f"Done! Added {added_count}, updated {len(updates)}, deleted {len(deletes)}.")


if __name__ == "__main__":
    main()
