"""Synthetic node/array tests. No hardware, firmware or CUDA execution."""
import copy
import importlib.util
import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from unittest.mock import patch
from test_compare_tensors import uuid_result

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("gpu_nodes", ROOT / "gpu-nodes.py")
N = importlib.util.module_from_spec(spec)
spec.loader.exec_module(N)
spec = importlib.util.spec_from_file_location("array_benchmark", ROOT / "benchmark-tensors.py")
B = importlib.util.module_from_spec(spec)
spec.loader.exec_module(B)
U = "GPU-11111111-1111-1111-1111-111111111111"
V = "GPU-22222222-2222-2222-2222-222222222222"


def row(uid=U, name="NVIDIA GeForce RTX 4090"):
    return f"{uid},{name},00000000:01:00.0,0x268410DE,24564,600.00"


def bundle(node="node-a", uid=U, label="stock"):
    return {"schema": N.SCHEMA, "kind": "benchmark", "status": "complete", "label": label,
            "nodes": [{"node": node, "runs": [{"uuid": uid, "status": "complete",
                         "result": uuid_result(label, uuid=uid)}]}]}


class NodeTests(unittest.TestCase):
    def test_family_variants_and_other_cards(self):
        for model in ("3050", "3050 Ti Laptop GPU", "3060", "3060 Ti", "3070", "3070 Ti",
                      "3080", "3080 Ti", "3090", "3090 Ti", "4050 Laptop GPU", "4060", "4060 Ti",
                      "4070", "4070 SUPER", "4070 Ti SUPER", "4080", "4080 SUPER", "4090", "4090 D"):
            # D is an OEM/regional suffix handled explicitly by the matcher.
            self.assertTrue(N.family("NVIDIA GeForce RTX " + model), model)
        for name in ("NVIDIA GeForce RTX 5090", "NVIDIA RTX 4000", "RTX 2080 Ti", "RTX 40900", "fake RTX 4090"):
            self.assertIsNone(N.family(name))

    def test_inventory_keeps_mixed_cards_and_blocks_array_unlock(self):
        with patch.object(N.subprocess, "run", return_value=SimpleNamespace(stdout=row()+"\n"+row(V, "NVIDIA GeForce RTX 3090"))):
            node = N.inventory("worker-01")
        self.assertEqual(len(node["gpus"]), 2)
        self.assertTrue(all(g["benchmark_candidate"] for g in node["gpus"]))
        self.assertTrue(all(g["firmware_unlock"]["status"] == "experimental-rtx-loader-candidate-requires-local-probe" for g in node["gpus"]))
        self.assertFalse(any(g["firmware_unlock"]["authorized"] for g in node["gpus"]))

    def test_bad_and_duplicate_inventory_rejected(self):
        for text in ("", "few,columns", row()+"\n"+row(), row("GPU-partial")):
            with patch.object(N.subprocess, "run", return_value=SimpleNamespace(stdout=text)), self.assertRaises(ValueError):
                N.inventory("node")

    def test_merge_and_duplicate_node_or_mixed_label_rejected(self):
        result = N.merge([bundle(), bundle("node-b", V)])
        self.assertEqual(len(result["nodes"]), 2)
        for other in (bundle(), bundle("node-b", V, "unlocked")):
            with self.assertRaises(ValueError):
                N.merge([bundle(), other])
        failed = bundle()
        failed["status"] = "failed"
        with self.assertRaises(ValueError):
            N.merge([failed])

    def test_compare_requires_identical_node_uuid_sets(self):
        for after in (bundle("node-b", U, "unlocked"), bundle("node-a", V, "unlocked")):
            with self.assertRaises(ValueError):
                N.compare(bundle(), after)
        bad = bundle()
        bad["nodes"][0]["runs"][0]["result"]["gpu_before"]["uuid"] = V
        with self.assertRaises(ValueError):
            N.indexed(bad, "stock")

    def test_compare_uses_original_strict_comparator(self):
        engine = SimpleNamespace(compare=lambda a, b: {"validated": True})
        with patch.object(N, "comparator", return_value=engine):
            report = N.compare(bundle(), bundle(label="unlocked"))
        self.assertTrue(report["cards"][0]["comparison"]["validated"])
        self.assertEqual(N.compare(bundle(), bundle(label="unlocked"))["status"], "complete")
        malformed = bundle()
        malformed["nodes"][0]["runs"][0]["result"]["status"] = "failed"
        with self.assertRaises(ValueError):
            N.merge([malformed])

    def test_plan_queries_inventory_but_never_starts_child(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "plan.json"
            with patch.object(N.subprocess, "run", return_value=SimpleNamespace(stdout=row())) as run:
                self.assertEqual(N.main(["benchmark", "--node", "a", "--label", "stock", "--output", str(output)]), 0)
            self.assertEqual(run.call_count, 1)
            self.assertEqual(json.loads(output.read_text())["status"], "planned")

    def test_execute_retains_failed_card_and_continues_array(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "run.json"
            def child(command, **kwargs):
                uid = U if command[command.index("--gpu")+1] == "0000:01:00.0" else V
                path = Path(command[command.index("--output")+1])
                self.assertEqual(kwargs["env"].get("GPU_UNLOCK_SELECTED_UUID"), None)
                path.write_text(json.dumps({"status": "failed" if uid == U else "complete", "gpu_before": {"uuid": uid}}))
                return SimpleNamespace(returncode=1 if uid == U else 0)
            node = {"node": "a", "gpus": [{"uuid": u, "pci.bus_id": f"0000:0{i}:00.0", "benchmark_candidate": True} for i,u in enumerate((U,V),1)]}
            with patch.object(N, "inventory", return_value=node), patch.object(N.subprocess, "run", side_effect=child), \
                 patch.object(N, "comparator", return_value=SimpleNamespace(validate=lambda *args: None, load_result=N.comparator().load_result)):
                self.assertEqual(N.main(["benchmark", "--node", "a", "--label", "stock", "--execute", "--output", str(output)]), 1)
            report = json.loads(output.read_text())
            self.assertEqual([r["status"] for r in report["nodes"][0]["runs"]], ["failed", "complete"])

    def test_existing_output_never_queries_hardware(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "keep.json"
            output.write_text("preserve")
            with patch.object(N, "inventory") as inv, self.assertRaises(SystemExit):
                N.main(["inventory", "--node", "a", "--output", str(output)])
            inv.assert_not_called()
            self.assertEqual(output.read_text(), "preserve")

    def test_unlock_plan_uses_stable_node_build_and_never_executes(self):
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / "plan.json"
            with patch.object(N.subprocess, "run", return_value=SimpleNamespace(stdout=row())) as run:
                self.assertEqual(N.main(["unlock", "--node", "rig-01", "--action", "Build", "--output", str(output)]), 0)
            self.assertEqual(run.call_count, 1)
            report = json.loads(output.read_text())
            self.assertEqual(report["status"], "planned")
            self.assertIn("Build", report["plan"])
            self.assertTrue(any("rig-01" in part for part in report["plan"]))


if __name__ == "__main__":
    unittest.main()
