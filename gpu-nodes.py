# SPDX-License-Identifier: GPL-2.0-only
"""Inventory RTX 30/40 nodes, benchmark GPU arrays and compare exported fleets.

Run locally on each node. Unlock actions delegate to the guarded RTX.ps1 workflow.
"""
import argparse
import csv
from datetime import datetime, timezone
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
UUID = re.compile(r"GPU-[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}")
FIELDS = ("uuid", "name", "pci.bus_id", "pci.device_id", "memory.total", "driver_version")
SCHEMA = "gpu-nodes-v1"


def require(value, message):
    if not value:
        raise ValueError(message)


def family(name):
    # Runtime enumeration covers OEM, VRAM, Ti, SUPER and Laptop variants.
    match = re.fullmatch(r"(?:NVIDIA\s+)?(?:GeForce\s+)?RTX\s+(30|40)[5-9]0(?:\s*[AD])?(?:\s+(?:Ti|SUPER|Laptop|GPU))*", name, re.I)
    return "RTX " + match[1] + " series" if match else None


def catalog():
    devices = {}
    for series in (30, 40):
        for device, entry in load(ROOT / f"rtx{series}-pci.json")["devices"].items():
            devices[device] = dict(entry, series=series)
    return devices


def inventory(node):
    require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,63}", node), "Use a node ID of 1..64 letters, digits, dots, hyphens or underscores")
    proc = subprocess.run(["nvidia-smi", "--query-gpu=" + ",".join(FIELDS),
                           "--format=csv,noheader,nounits"], check=True,
                          capture_output=True, text=True, timeout=30)
    devices, seen = [], set()
    models = catalog()
    for row in csv.reader(proc.stdout.splitlines()):
        require(len(row) == len(FIELDS), "Incomplete NVIDIA inventory row")
        gpu = dict(zip(FIELDS, (part.strip() for part in row)))
        require(UUID.fullmatch(gpu["uuid"]), "Missing full GPU UUID")
        gpu["uuid"] = gpu["uuid"].lower()
        # nvidia-smi accepts the canonical GPU- prefix.
        gpu["uuid"] = "GPU-" + gpu["uuid"][4:]
        require(gpu["uuid"] not in seen, "Duplicate GPU UUID")
        seen.add(gpu["uuid"])
        identity = re.fullmatch(r"0x([0-9a-fA-F]{4})10[dD][eE]", gpu["pci.device_id"])
        model = models.get(identity[1].lower()) if identity else None
        gpu["family"] = f"RTX {model['series']} series" if model else None
        gpu["benchmark_candidate"] = model is not None
        devices.append(gpu)
    require(1 <= len(devices) <= 16, "Expected one to sixteen NVIDIA devices")
    evidence = {item["device_id"]: item for item in load(ROOT / "unlock-evidence.json")["devices"]}
    for gpu in devices:
        status = ("experimental-rtx-loader-candidate-requires-local-probe" if gpu["benchmark_candidate"]
                  else "outside-pinned-rtx-catalog")
        gpu["firmware_unlock"] = {"status": status, "authorized": False}
        identity = gpu["pci.device_id"][2:6].lower()
        if identity in evidence:
            gpu["published_evidence"] = evidence[identity]
    return {"node": node, "gpus": devices}


def load(path):
    return comparator().load_result(Path(path))


def comparator():
    spec = importlib.util.spec_from_file_location("compare_tensors", ROOT / "compare-tensors.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def merge(reports):
    nodes, seen = [], set()
    labels = set()
    for report in reports:
        require(report.get("schema") == SCHEMA and report.get("kind") == "benchmark",
                "Merge requires node benchmark bundles")
        require(report.get("status") == "complete", "Cannot merge failed or planned bundles")
        labels.add(report.get("label"))
        results = indexed(report, report.get("label"))
        for result in results.values():
            comparator().validate(result, report.get("label"))
        for node in report["nodes"]:
            require(node["node"] not in seen, "Duplicate node ID: " + node["node"])
            seen.add(node["node"])
            nodes.append(node)
    require(len(labels) == 1 and labels <= {"stock", "unlocked"}, "Bundles need the same stock/unlocked label")
    require(nodes, "No nodes to merge")
    return {"schema": SCHEMA, "kind": "benchmark", "status": "complete",
            "label": labels.pop(), "nodes": nodes}


def indexed(report, label):
    require(report.get("schema") == SCHEMA and report.get("kind") == "benchmark" and
            report.get("status") == "complete" and report.get("label") == label,
            "Expected complete " + label + " benchmark bundle")
    items = {}
    for node in report["nodes"]:
        for run in node["runs"]:
            key = (node["node"], run["uuid"])
            require(key not in items, "Duplicate node/GPU result")
            require(run["status"] == "complete", "Failed GPU result")
            result = run["result"]
            require(result.get("gpu_before", {}).get("uuid") == key[1], "Result UUID differs from bundle UUID")
            items[key] = result
    require(items, "Bundle has no GPU results")
    return items


def compare(before, after):
    stock, unlocked = indexed(before, "stock"), indexed(after, "unlocked")
    require(stock.keys() == unlocked.keys(), "Node/GPU sets differ; no cards may be silently dropped")
    engine = comparator()
    cards = [{"node": key[0], "uuid": key[1], "comparison": engine.compare(stock[key], unlocked[key])}
             for key in sorted(stock)]
    return {"schema": SCHEMA, "kind": "comparison", "status": "complete", "cards": cards,
            "purpose": "Independent per-card comparisons; no pooled VRAM or distributed throughput measurement"}


def benchmark(args, node, report, output):
    selected = (["GPU-" + uid[4:].lower() for uid in args.gpu] if args.gpu else
                [g["uuid"] for g in node["gpus"] if g["benchmark_candidate"]])
    require(selected and len(selected) == len(set(selected)), "Select at least one GPU, without duplicates")
    available = {g["uuid"]: g for g in node["gpus"]}
    for uid in selected:
        require(uid in available and available[uid]["benchmark_candidate"], "GPU is missing or outside RTX 30/40: " + uid)
    node["runs"] = [{"uuid": uid, "status": "planned"} for uid in selected]
    report["label"] = args.label
    if not args.execute:
        report["status"] = "planned"
        return
    folder = output.with_suffix(output.suffix + ".d")
    folder.mkdir()  # Never reuse a previous run directory.
    report["status"] = "complete"
    for run in node["runs"]:
        result_path = folder / (run["uuid"] + ".json")
        command = [sys.executable, str(ROOT / "benchmark-tensors.py"), "--gpu", available[run["uuid"]]["pci.bus_id"],
                   "--label", args.label, "--output", str(result_path), "--n", str(args.n),
                   "--samples", str(args.samples), "--trials", str(args.trials),
                   "--warmup-seconds", str(args.warmup_seconds)]
        try:
            env = os.environ.copy()
            env.pop("GPU_UNLOCK_SELECTED_UUID", None)
            completed = subprocess.run(command, env=env, check=False)
            result = load(result_path)
            require(completed.returncode == 0 and result.get("status") == "complete", "Child benchmark failed")
            require(result.get("gpu_before", {}).get("uuid") == run["uuid"], "Child UUID mismatch")
            comparator().validate(result, args.label)
            run.update(status="complete", result=result)
        except (OSError, ValueError, KeyError) as error:
            run.update(status="failed", error=type(error).__name__)
            if result_path.exists():
                try:
                    run["result"] = load(result_path)
                except (OSError, ValueError):
                    pass
            report["status"] = "failed"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    for action in ("inventory", "benchmark", "unlock"):
        p = commands.add_parser(action)
        p.add_argument("--node", required=True, help="Stable, user-chosen node ID; no hostname is collected")
        p.add_argument("--output", required=True, type=Path)
        if action == "unlock":
            p.add_argument("--action", dest="unlock_action", choices=("Check", "Build", "Probe", "StageUnlock"), default="Check")
            p.add_argument("--work-directory", type=Path, help="Persistent local per-node build directory")
            p.add_argument("--drive", help="Dedicated FAT32 USB drive letter")
            p.add_argument("--powershell", default="powershell.exe")
            p.add_argument("--cargo", default="cargo")
            p.add_argument("--inputs", type=Path)
            p.add_argument("--execute", action="store_true")
        if action == "benchmark":
            p.add_argument("--label", required=True, choices=("stock", "unlocked"))
            p.add_argument("--gpu", action="append", help="Full UUID; repeat to select a subset")
            p.add_argument("--execute", action="store_true", help="Run sequential per-card benchmarks; default is a plan")
            p.add_argument("--n", type=int, default=4096)
            p.add_argument("--samples", type=int, default=30)
            p.add_argument("--trials", type=int, default=3)
            p.add_argument("--warmup-seconds", type=float, default=2.0)
    p = commands.add_parser("merge")
    p.add_argument("inputs", nargs="+", type=Path)
    p.add_argument("--output", required=True, type=Path)
    p = commands.add_parser("compare")
    p.add_argument("--before", required=True, type=Path)
    p.add_argument("--after", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    args = parser.parse_args(argv)
    output = args.output.resolve()
    output.parent.mkdir(parents=True, exist_ok=True)
    try:
        stream = output.open("x", encoding="utf-8")
    except FileExistsError:
        parser.error("Output already exists; choose a new path")
    report = {"schema": SCHEMA, "kind": args.action, "status": "failed"}
    try:
        if args.action in ("inventory", "benchmark", "unlock"):
            node = inventory(args.node)
            report.update(nodes=[node], status="complete")
            if args.action == "benchmark":
                benchmark(args, node, report, output)
            elif args.action == "unlock":
                require(all(g["benchmark_candidate"] for g in node["gpus"]), "Every installed NVIDIA card must be in the RTX catalog")
                work = (args.work_directory or ROOT / ".local" / "nodes" / args.node).resolve()
                command = [args.powershell, "-NoProfile", "-File", str(ROOT / "RTX.ps1"),
                           "-Action", args.unlock_action,
                           "-WorkDirectory", str(work), "-Cargo", args.cargo]
                if args.drive:
                    require(re.fullmatch(r"[D-Zd-z]", args.drive), "Use a USB drive letter D..Z")
                    command += ["-Drive", args.drive.upper()]
                if args.inputs:
                    command += ["-Inputs", str(args.inputs.resolve())]
                report["plan"] = command
                report["status"] = "planned"
                if args.execute:
                    completed = subprocess.run(command + ["-Execute"], check=False)
                    report["status"] = "complete" if completed.returncode == 0 else "failed"
        elif args.action == "merge":
            report = merge([load(path) for path in args.inputs])
        else:
            report = compare(load(args.before), load(args.after))
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError) as error:
        report.update(status="failed", error=type(error).__name__)
        print(str(error), file=sys.stderr)
    finally:
        report["created_utc"] = datetime.now(timezone.utc).isoformat()
        with stream:
            json.dump(report, stream, indent=2, allow_nan=False)
            stream.write("\n")
    return 1 if report["status"] == "failed" else 0


if __name__ == "__main__":
    raise SystemExit(main())
