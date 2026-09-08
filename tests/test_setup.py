import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class ConfigurationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.config = Path(self.temp.name) / 'node.conf'
        self.overrides = Path(self.temp.name) / 'overrides.conf'
        self.env = {k: v for k, v in os.environ.items()
                    if k not in ('FE_HEAP_SIZE', 'BE_MEM_LIMIT')}

    def render(self, role, **env):
        return subprocess.run(
            ['bash', str(ROOT / 'scripts/configure-node.sh'), role,
             str(self.config), str(self.overrides)],
            env={**self.env, **env}, capture_output=True, text=True)

    def test_legacy_and_current_jvm_options_survive_heap_override(self):
        for option in ('JAVA_OPTS', 'JAVA_OPTS_FOR_JDK_11'):
            with self.subTest(option=option):
                defaults = self.config.with_suffix('.conf.image-defaults')
                defaults.unlink(missing_ok=True)
                self.config.write_text(f'{option} = "-Xmx8192m -XX:+UseG1GC --add-opens=java.base/java.util=ALL-UNNAMED"\n')
                self.overrides.write_text('http_port = 8030\n')
                result = self.render('fe', FE_HEAP_SIZE='512m')
                self.assertEqual(result.returncode, 0, result.stderr)
                text = self.config.read_text()
                self.assertIn(f'{option} = "-Xmx512m', text)
                self.assertIn('--add-opens=java.base/java.util=ALL-UNNAMED', text)
                self.assertNotIn('-Xmx8192m', text)

    def test_backend_defaults_and_repeatable_overrides(self):
        original = 'JAVA_OPTS="--add-opens=java.base/java.util=ALL-UNNAMED"\ndatacache_mem_size=20%\nmem_limit=90%\n'
        self.config.write_text(original)
        self.overrides.write_text('mem_limit = 80%\n')
        self.assertEqual(self.render('be', BE_MEM_LIMIT='768M').returncode, 0)
        first = self.config.read_text()
        self.assertIn('datacache_mem_size=20%', first)
        self.assertIn('JAVA_OPTS=', first)
        self.assertEqual(first.count('mem_limit'), 1)
        self.assertIn('mem_limit = 768M', first)
        self.assertEqual(self.render('be', BE_MEM_LIMIT='768M').returncode, 0)
        self.assertEqual(first, self.config.read_text())
        self.overrides.write_text('')
        self.assertEqual(self.render('be').returncode, 0)
        self.assertEqual(self.config.read_text().strip(), original.strip())

    def test_invalid_memory_setting_leaves_config_untouched(self):
        self.config.write_text('JAVA_OPTS="-Xmx8g"\nmem_limit=80%\n')
        self.overrides.write_text('mem_limit=80%\n')
        original = self.config.read_text()
        for role, env in [('fe', {'FE_HEAP_SIZE': '4g\ninvalid=true'}),
                          ('be', {'BE_MEM_LIMIT': 'unlimited'})]:
            self.assertNotEqual(self.render(role, **env).returncode, 0)
            self.assertEqual(self.config.read_text(), original)


class ComposeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        configured = os.environ.get('COMPOSE_COMMAND')
        if configured:
            cls.command = shlex.split(configured)
        elif shutil.which('docker'):
            cls.command = ['docker', 'compose']
        else:
            raise unittest.SkipTest('Set COMPOSE_COMMAND to a Compose v2 executable')

    def config(self, version, project='starrocks'):
        env = dict(os.environ, STARROCKS_VERSION=version)
        return json.loads(subprocess.check_output(
            self.command + ['--env-file', '/dev/null', '-p', project,
                            'config', '--format', 'json'], cwd=ROOT, env=env, text=True))

    def test_versions_select_matching_images_and_disjoint_volumes(self):
        volumes = set()
        for version in ('3.4.5', '3.5.5', '4.1.0'):
            config = self.config(version)
            self.assertEqual(len(config['services']), 6)
            for name, service in config['services'].items():
                self.assertEqual(service['image'], f'starrocks/{name[:2]}-ubuntu:{version}')
                self.assertNotIn('build', service)
            selected = {v['name'] for v in config['volumes'].values()}
            self.assertEqual(len(selected), 12)
            self.assertTrue(volumes.isdisjoint(selected))
            volumes.update(selected)
        custom = self.config('4.1.0', 'custom')
        self.assertTrue(all(v['name'].startswith('custom-4.1.0-') for v in custom['volumes'].values()))

    def test_missing_version_is_rejected(self):
        env = {k: v for k, v in os.environ.items() if k != 'STARROCKS_VERSION'}
        result = subprocess.run(self.command + ['--env-file', '/dev/null', 'config'],
                                cwd=ROOT, env=env, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('STARROCKS_VERSION', result.stderr)


class InitializationTests(unittest.TestCase):
    def run_init(self, mode):
        with tempfile.TemporaryDirectory() as directory:
            temp = Path(directory)
            docker = temp / 'docker'
            docker.write_text('''#!/usr/bin/env python3
import json, os, pathlib, sys
query = sys.argv[-1]
mode = os.environ['MOCK_MODE']
state_path = pathlib.Path(os.environ['MOCK_STATE'])
state = json.loads(state_path.read_text()) if state_path.exists() else {'fe': ['172.30.0.10'], 'be': []}
with open(os.environ['MOCK_LOG'], 'a') as log: log.write(query + '\\n')
if mode in ['existing', 'not_alive']:
    state = {'fe': ['172.30.0.10', '172.30.0.11', '172.30.0.12'], 'be': ['172.30.0.20', '172.30.0.21', '172.30.0.22']}
if query.startswith('SELECT'): print('1'); sys.exit(0)
if query.startswith('ALTER'):
    if mode == 'fail_registration': sys.exit(42)
    role = 'fe' if 'FOLLOWER' in query else 'be'
    state[role].append(query.split("'")[1].split(':')[0])
    state_path.write_text(json.dumps(state))
else:
    role = 'fe' if 'FRONTENDS' in query else 'be'
    print('IP\\t' + ('EditLogPort' if role == 'fe' else 'HeartbeatPort') + '\\tAlive')
    for host in state[role]: print(host + '\\t' + ('9010' if role == 'fe' else '9050') + '\\t' + ('false' if mode == 'not_alive' else 'true'))
''')
            docker.chmod(0o755)
            env = dict(os.environ, PATH=str(temp) + ':' + os.environ['PATH'],
                       MOCK_MODE=mode, MOCK_STATE=str(temp / 'state.json'),
                       MOCK_LOG=str(temp / 'calls'), INIT_TIMEOUT_SECONDS='1')
            result = subprocess.run(['bash', str(ROOT / 'init-cluster.sh')], env=env,
                                    capture_output=True, text=True, timeout=10)
            return result, (temp / 'calls').read_text()

    def test_fresh_cluster_registers_five_nodes(self):
        result, calls = self.run_init('fresh')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(calls.count('ALTER SYSTEM'), 5)

    def test_existing_cluster_is_not_registered_again(self):
        result, calls = self.run_init('existing')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotIn('ALTER SYSTEM', calls)

    def test_registration_errors_are_propagated(self):
        result, calls = self.run_init('fail_registration')
        self.assertEqual(result.returncode, 42)
        self.assertEqual(calls.count('ALTER SYSTEM'), 1)
        self.assertNotIn('initialization complete', result.stdout)

    def test_unhealthy_nodes_do_not_report_success(self):
        result, _ = self.run_init('not_alive')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('Timed out', result.stderr)
        self.assertNotIn('initialization complete', result.stdout)


if __name__ == '__main__':
    unittest.main()
