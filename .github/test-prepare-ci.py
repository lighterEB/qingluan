"""Offline integration checks for the hosted CI setup, using a local SDK archive."""
import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().with_name('prepare-ci.mjs')


class PrepareTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix='ci setup ')
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.runtime = self.root / 'apps/runtime'
        self.runtime.mkdir(parents=True)
        self.runner = self.root / 'runner'
        self.runner.mkdir()
        sdk = self.root / 'flutter'
        sdk.mkdir()
        subprocess.run(['git', 'init', '-q'], cwd=sdk, check=True)
        subprocess.run(['git', '-c', 'user.name=fixture', '-c', 'user.email=ci@example.invalid',
                        'commit', '-qm', 'sdk', '--allow-empty'], cwd=sdk, check=True)
        self.revision = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=sdk, text=True).strip()
        self.archive = self.root / 'sdk.tar.xz'
        subprocess.run(['tar', '-cJf', self.archive, 'flutter'], cwd=self.root, check=True)
        self.path_file = self.root / 'path'
        curl = self.root / 'curl'
        curl.write_text('''#!/bin/sh
set -eu
while [ "$1" != --output ]; do shift; done
cp sdk.tar.xz "$2"
''')
        curl.chmod(0o755)

    def prepare(self, *, build='exit 0', **env):
        scripts = {name: 'exit 0' for name in ['format:check', 'lint', 'typecheck', 'check:spikes', 'test']}
        scripts.update({'build': build, 'test:spikes': 'echo done > finished'})
        (self.runtime / 'package.json').write_text(json.dumps({'name': 'fixture', 'scripts': scripts}))
        settings = dict(PATH=str(self.root) + os.pathsep + os.environ['PATH'], HOME=str(self.root),
                        RUNNER_ENVIRONMENT='github-hosted', RUNNER_TEMP=str(self.runner),
                        GITHUB_PATH=str(self.path_file), FLUTTER_ARCHIVE='stable/linux/sdk.tar.xz',
                        FLUTTER_SHA256=hashlib.sha256(self.archive.read_bytes()).hexdigest(),
                        FLUTTER_REVISION=self.revision)
        return subprocess.run(['bun', SCRIPT], cwd=self.root, env={**settings, **env},
                              capture_output=True, text=True, timeout=30)

    def test_wrong_digest_blocks_extraction_and_waits_for_runtime(self):
        result = self.prepare(FLUTTER_SHA256='0' * 64)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('checksum mismatch', result.stderr)
        self.assertFalse(self.path_file.exists())
        self.assertEqual(list(self.runner.iterdir()), [])
        self.assertTrue((self.runtime / 'finished').exists())

    def test_revision_mismatch_does_not_publish_path(self):
        result = self.prepare(FLUTTER_REVISION='b' * 40)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('revision mismatch', result.stderr)
        self.assertFalse(self.path_file.exists())

    def test_runtime_failure_is_not_masked_by_sdk_success(self):
        result = self.prepare(build='exit 23')
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('run build failed', result.stderr)
        self.assertEqual(self.path_file.read_text().strip(), str(self.runner / 'flutter/bin'))
        self.assertFalse((self.runtime / 'finished').exists())

    def test_self_hosted_keeps_preinstalled_sdk(self):
        result = self.prepare(RUNNER_ENVIRONMENT='self-hosted', FLUTTER_ARCHIVE='')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.runtime / 'finished').exists())
        self.assertFalse(self.path_file.exists())

    def test_verified_sdk_and_runtime_are_both_ready(self):
        result = self.prepare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue((self.runtime / 'finished').exists())
        self.assertEqual(self.path_file.read_text().strip(), str(self.runner / 'flutter/bin'))
        self.assertFalse((self.runner / 'flutter.tar.xz').exists())


if __name__ == '__main__':
    unittest.main()
