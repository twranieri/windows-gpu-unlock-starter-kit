"""Fleet planning and SSH transport fixtures; no network or hardware actions."""
import base64
import copy
import importlib.util
import json
from pathlib import Path
from types import SimpleNamespace
import unittest
from unittest.mock import patch

spec=importlib.util.spec_from_file_location('gpu_fleet',Path(__file__).resolve().parents[1]/'gpu-fleet.py')
F=importlib.util.module_from_spec(spec)
spec.loader.exec_module(F)

def config():
    return {'schema_version':1,'nodes':[{'id':'one','host':'user@rig-one','kit_path':r"C:\GPU Kit's Folder",'drive':'E'}]}

class FleetTests(unittest.TestCase):
    def test_plan_quotes_remote_paths_and_passes_exact_action(self):
        plans=F.plan(config(),'unlock',None,'Build','fixture')
        command=plans[0]['command']
        script=base64.b64decode(command[-1].split()[-1]).decode('utf-16-le')
        self.assertIn("'C:\\GPU Kit''s Folder'",script)
        self.assertIn("'--action' 'Build'",script)
        self.assertIn('BatchMode=yes',command)
        self.assertNotIn('StrictHostKeyChecking=no',command)
        self.assertNotIn('ExecutionPolicy',script)

    def test_rejects_duplicate_nodes_or_unsafe_host(self):
        for change in ('duplicate','host','path'):
            c=config()
            if change=='duplicate': c['nodes']*=2
            elif change=='host': c['nodes'][0]['host']='-oProxyCommand=bad'
            else: c['nodes'][0]['kit_path']='relative/path'
            with self.assertRaises(ValueError): F.plan(c,'inventory',None,'Check','fixture')

    def test_execute_retains_failure_and_continues_other_nodes(self):
        c=config()
        c['nodes'].append(dict(c['nodes'][0],id='two',host='rig-two'))
        plans=F.plan(c,'inventory',None,'Check','fixture')
        payload={'schema':'gpu-nodes-v1','status':'complete','nodes':[{'node':'two','gpus':[]}]}
        output='progress\nGPU_FLEET_RESULT_BEGIN\n'+json.dumps(payload)+'\nGPU_FLEET_RESULT_END'
        with patch.object(F.subprocess,'run',side_effect=[OSError('fixture'),SimpleNamespace(returncode=0,stdout=output,stderr='')]):
            records=F.execute(plans)
        self.assertEqual([r['status'] for r in records],['failed','complete'])

    def test_refuses_wrong_node_response(self):
        plans=F.plan(config(),'inventory',None,'Check','fixture')
        payload={'schema':'gpu-nodes-v1','status':'complete','nodes':[{'node':'wrong'}]}
        with patch.object(F.subprocess,'run',return_value=SimpleNamespace(returncode=0,stderr='',stdout='GPU_FLEET_RESULT_BEGIN'+json.dumps(payload)+'GPU_FLEET_RESULT_END')):
            self.assertEqual(F.execute(plans)[0]['status'],'failed')

if __name__=='__main__': unittest.main()
