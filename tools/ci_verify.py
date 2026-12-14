"""Lightweight proof that the current HEAD passed the free GitHub Actions CI.

Heavy tests and builds run only in GitHub Actions
(gates/test/android/worker-d1). This script reads the latest master run
over the network; it does not compile or run the app on the developer
machine.
"""

import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REQUIRED_JOBS = {"gates", "test", "android", "worker-d1"}
REQUIRED_ARTIFACTS = {"apk-release", "appbundle", "visual-identity-sheets"}


def call(*args, json_output=True):
    proc = subprocess.run(
        list(args), cwd=ROOT, capture_output=True, text=True,
        encoding="utf-8", errors="replace",
    )
    if proc.returncode != 0:
        raise RuntimeError(f"{' '.join(args)} failed: {proc.stderr.strip() or proc.stdout.strip()}")
    return json.loads(proc.stdout) if json_output else proc.stdout.strip()


def fail(message):
    print("CI_FAIL: " + message)
    return 1


def main():
    try:
        head = call("git", "rev-parse", "HEAD", json_output=False)
        repo = call("gh", "repo", "view", "--json", "nameWithOwner")["nameWithOwner"]
        runs = call("gh", "run", "list", "--branch", "master", "--limit", "1",
                    "--json", "databaseId,headSha,conclusion,status,url,displayTitle")
        if not runs:
            return fail("no master workflow run")
        run = runs[0]
        if run["status"] != "completed" or run["conclusion"] != "success":
            return fail(f"latest run {run['url']} is {run['status']}/{run['conclusion']}")
        if run["headSha"] != head:
            return fail(f"latest run is for {run['headSha'][:8]}, HEAD is {head[:8]}")
        jobs = call("gh", "run", "view", str(run["databaseId"]), "--json", "jobs")["jobs"]
        results = {j["name"]: j["conclusion"] for j in jobs}
        bad = {name: status for name, status in results.items() if status != "success"}
        if bad or not REQUIRED_JOBS <= set(results):
            return fail(f"jobs={results}")
        artifacts = call("gh", "api",
                         f"repos/{repo}/actions/runs/{run['databaseId']}/artifacts")
        names = {a["name"] for a in artifacts.get("artifacts", [])}
        if not REQUIRED_ARTIFACTS <= names:
            return fail(f"artifacts={sorted(names)}")
    except (RuntimeError, ValueError, KeyError) as error:
        return fail(str(error))
    print(f"CI_PASS {run['url']} head={head[:8]} jobs={sorted(results)} "
          f"artifacts={sorted(names)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
