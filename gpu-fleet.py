# SPDX-License-Identifier: GPL-2.0-only
"""Run the node workflow over existing Windows OpenSSH connections. Default: plan."""
import argparse
import base64
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import sys
import uuid

ROOT = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("gpu_nodes", ROOT / "gpu-nodes.py")
N = importlib.util.module_from_spec(spec)
spec.loader.exec_module(N)


def quote(value):
    N.require(isinstance(value, str) and "\x00" not in value and "\n" not in value and "\r" not in value,
              "Invalid node argument")
    return "'" + value.replace("'", "''") + "'"


def plan(config, action, label, unlock_action, job):
    N.require(config.get("schema_version") == 1 and isinstance(config.get("nodes"), list) and config["nodes"],
              "Fleet configuration needs schema_version=1 and a nonempty nodes list")
    nodes, seen = [], set()
    for node in config["nodes"]:
        name = node.get("id", "")
        N.require(isinstance(name,str) and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,63}", name) and name not in seen,
                  "Node IDs must be unique letters/digits/dots/hyphens/underscores")
        seen.add(name)
        host = node.get("host", "")
        N.require(isinstance(host,str) and re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.@-]*", host), "Use an SSH hostname or configured alias")
        kit = node.get("kit_path", "")
        N.require(isinstance(kit,str) and re.match(r"^[A-Za-z]:[\\/]", kit), "kit_path must be an absolute Windows directory on the node")
        report = kit.rstrip("\\/") + f"\\.local\\nodes\\{name}\\fleet-{job}.json"
        argv = ["gpu-nodes.py", action, "--node", name, "--output", report]
        if action == "benchmark":
            N.require(label in ("stock", "unlocked"), "Benchmark needs --label stock or unlocked")
            argv += ["--label", label, "--execute"]
        if action == "unlock":
            argv += ["--action", unlock_action, "--execute"]
            if node.get("drive"):
                N.require(re.fullmatch(r"[D-Zd-z]", node["drive"]), "Use a USB drive letter D..Z")
                argv += ["--drive", node["drive"]]
            if node.get("cargo"):
                argv += ["--cargo", node["cargo"]]
        script = ("$ErrorActionPreference='Stop'; Set-Location -LiteralPath " + quote(kit) +
                  "; & " + quote(node.get("python", "python")) + " " + " ".join(quote(a) for a in argv) +
                  "; $nodeExit=$LASTEXITCODE; Write-Output 'GPU_FLEET_RESULT_BEGIN'; Get-Content -LiteralPath " +
                  quote(report) + "; Write-Output 'GPU_FLEET_RESULT_END'; exit $nodeExit")
        encoded = base64.b64encode(script.encode("utf-16-le")).decode("ascii")
        nodes.append({"node": name, "host": host, "action": action,
                      "operation": unlock_action if action == "unlock" else action,
                      "label": label, "node_arguments": argv, "remote_report": report,
                      "command": ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=15", "--", host,
                                  "powershell.exe -NoProfile -EncodedCommand " + encoded]})
    return nodes


def execute(plans):
    records = []
    for item in plans:
        print(f"{item['node']}: {item['action']}", flush=True)
        record = {"node": item["node"], "status": "failed"}
        try:
            completed = subprocess.run(item["command"], capture_output=True, text=True,
                                       encoding="utf-8", errors="replace", timeout=7200)
            # Keep terminal diagnostics in the local terminal, outside portable result bundles.
            if completed.stderr:
                print(completed.stderr, file=sys.stderr)
            pieces = completed.stdout.split("GPU_FLEET_RESULT_BEGIN", 1)
            N.require(len(pieces) == 2 and "GPU_FLEET_RESULT_END" in pieces[1], "Missing remote node result")
            payload = json.loads(pieces[1].split("GPU_FLEET_RESULT_END",1)[0])
            N.require(payload.get("schema") == N.SCHEMA and len(payload.get("nodes",[])) == 1 and
                      payload["nodes"][0]["node"] == item["node"], "Remote node result identity mismatch")
            record["result"] = payload
            if completed.returncode == 0 and payload.get("status") == "complete":
                record["status"] = "complete"
        except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
            record["error"] = type(error).__name__
        records.append(record)
    return records


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--config", required=True, type=Path)
    p.add_argument("--action", choices=("inventory", "benchmark", "unlock"), default="inventory")
    p.add_argument("--label", choices=("stock", "unlocked"))
    p.add_argument("--unlock-action", choices=("Check", "Build", "Probe", "StageUnlock"), default="Check")
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--execute", action="store_true")
    args = p.parse_args(argv)
    try:
        plans = plan(N.load(args.config), args.action, args.label, args.unlock_action, uuid.uuid4().hex)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        stream = args.output.open("x", encoding="utf-8")
    except (OSError, ValueError, TypeError, KeyError) as error:
        p.error(str(error))
    report = {"schema": "gpu-fleet-v1", "status": "planned", "plans": plans}
    try:
        if args.execute:
            records = execute(plans)
            report = {"schema": "gpu-fleet-v1", "status": "complete" if all(r["status"] == "complete" for r in records) else "failed", "nodes": records}
            if report["status"] == "complete" and args.action == "benchmark":
                report = N.merge([item["result"] for item in records])
    except (OSError, ValueError, TypeError, KeyError) as error:
        report.update(status="failed", error=type(error).__name__)
    finally:
        with stream:
            json.dump(report, stream, indent=2, allow_nan=False)
            stream.write("\n")
    return 1 if report["status"] == "failed" else 0


if __name__ == "__main__":
    raise SystemExit(main())
