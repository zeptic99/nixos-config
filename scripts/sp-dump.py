#!/usr/bin/env python3
import json
import pathlib
import subprocess
import sys
import urllib.error
import urllib.request

BASE_URL = "http://127.0.0.1:3876"
TOKEN_FILE = pathlib.Path.home() / ".config/sp-bridge/token"
FENCE = "`" * 3

PROMPT_HEADER = f"""Here is my current Super Productivity state (projects, tags, and open tasks).
When I ask you to organize, add, update, or clean up tasks, reply with a single JSON code block matching this exact schema:

{FENCE}json
{{
  "add": [
    {{
      "title": "New parent task title",
      "projectId": "existing-project-id",
      "tagIds": [],
      "timeEstimate": 1800000,
      "dueDay": "YYYY-MM-DD",
      "notes": "Optional notes",
      "subtasks": [
        {{
          "title": "Subtask of this new parent",
          "timeEstimate": 900000,
          "notes": "Optional notes"
        }}
      ]
    }}
  ],
  "update": [
    {{
      "id": "existing-task-id",
      "title": "Updated title",
      "projectId": "optional-project-id",
      "tagIds": [],
      "timeEstimate": 3600000,
      "dueDay": "YYYY-MM-DD",
      "notes": "Updated notes",
      "isDone": false
    }}
  ],
  "delete": [
    "existing-task-id-to-remove"
  ]
}}
{FENCE}

Rules:
- timeEstimate is in milliseconds (30m = 1800000, 1h = 3600000). Omit unused optional fields.
- Only use existing projectId and tagIds from the snapshot below (projects and tags cannot be created via the API).
- Omit any empty action arrays ("add", "update", "delete") you do not need.
- To create a NEW parent task with subtasks in one step, put them in a "subtasks" array inside that parent object (omit "projectId" and "parentId" on items inside "subtasks").
- To add a subtask to an ALREADY EXISTING task, put it directly in "add" with "parentId" and OMIT "projectId".
- Only one level of subtask nesting is supported. Do not set "parentId" inside "update".

Current State:
"""


def api_get(path):
    headers = {"Content-Type": "application/json"}
    if TOKEN_FILE.exists():
        token = TOKEN_FILE.read_text().strip()
        if token:
            headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(f"{BASE_URL}{path}", headers=headers, method="GET")
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            parsed = json.loads(resp.read().decode("utf-8"))
            if isinstance(parsed, dict) and "ok" in parsed and "data" in parsed:
                return parsed["data"]
            return parsed
    except urllib.error.HTTPError as e:
        sys.exit(f"API HTTP {e.code} on GET {path}: {e.read().decode('utf-8', errors='replace')}")
    except urllib.error.URLError as e:
        sys.exit(f"Cannot reach Super Productivity at {BASE_URL} ({e.reason}). Is the app open?")


def main():
    projects = api_get("/projects") or []
    tasks = api_get("/tasks") or []
    try:
        tags = api_get("/tags") or []
    except SystemExit:
        tags = []

    clean_projects = [
        {"id": p.get("id"), "title": p.get("title")}
        for p in projects
        if not p.get("isHiddenFromMenu") and not p.get("isArchived")
    ]
    clean_tags = [{"id": t.get("id"), "title": t.get("title")} for t in tags]
    clean_tasks = [
        {
            k: t[k]
            for k in ("id", "title", "projectId", "tagIds", "parentId", "timeEstimate", "dueDay", "notes")
            if t.get(k) not in (None, "", [], 0)
        }
        for t in tasks
        if not t.get("isDone")
    ]

    snapshot = {
        "projects": clean_projects,
        "tags": clean_tags,
        "openTasks": clean_tasks,
    }
    output = PROMPT_HEADER + json.dumps(snapshot, indent=2)

    if "--stdout" in sys.argv:
        print(output)
    else:
        subprocess.run(["wl-copy"], input=output.encode("utf-8"), check=True)
        print(f"Copied {len(clean_projects)} projects, {len(clean_tags)} tags, and {len(clean_tasks)} open tasks to clipboard.")


if __name__ == "__main__":
    main()
