"""Offline checks: never call the live publish API."""
import hashlib
import json
import os
import subprocess
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest.mock import patch

import publish
import release_candidate as candidate


SOURCE = 'a' * 40
REPO = 'example/qingluan'
VERSION = '0.1.0-alpha.3'
RUN = dict(id=123, run_attempt=2, event='push', path='.github/workflows/ci.yml',
           head_branch='main', head_sha=SOURCE, status='completed', conclusion='success',
           repository=dict(id=1, full_name=REPO, private=False), head_repository=dict(full_name=REPO))


def jobs(prefix=''):
    result = [dict(name=prefix + 'CI scope', conclusion='success')]
    for target, (name, _) in candidate.TARGETS.items():
        platform = 'Linux' if target == 'linux-x64' else 'desktop'
        step = dict(name=f'Archive verified {platform} candidate', conclusion='success')
        result.append(dict(name=prefix + name, conclusion='success', steps=[step]))
    return result


class CandidateTests(unittest.TestCase):
    def test_only_successful_same_repository_main_run_with_real_archives(self):
        candidate.check_run(RUN, jobs(), REPO, SOURCE)
        manual = dict(RUN, event='workflow_dispatch', path='.github/workflows/release.yml')
        candidate.check_run(manual, jobs('build / '), REPO, SOURCE)
        for changes in [dict(head_branch='other'), dict(head_sha='b' * 40),
                        dict(event='pull_request'), dict(event='workflow_dispatch'),
                        dict(head_repository={'full_name': 'fork/project'}),
                        dict(conclusion='failure'), dict(status='in_progress')]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                candidate.check_run({**RUN, **changes}, jobs(), REPO, SOURCE)
        for edit in ('missing', 'skipped', 'duplicate', 'no_upload'):
            entries = jobs()
            if edit == 'missing':
                entries.pop()
            elif edit == 'skipped':
                entries[-1]['conclusion'] = 'skipped'
            elif edit == 'duplicate':
                entries.append(entries[-1])
            else:
                entries[-1]['steps'][0]['conclusion'] = 'skipped'
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                candidate.check_run(RUN, entries, REPO, SOURCE)

    @patch('release_candidate.time.sleep')
    @patch('release_candidate.subprocess.run')
    def test_only_interrupted_download_is_retried(self, run, sleep):
        def transfer(args, stdout, **kwargs):
            if run.call_count == 1:
                stdout.write(b'incomplete data')
                return subprocess.CompletedProcess(args, 1, stderr=b'unexpected EOF')
            stdout.write(b'complete')
            return subprocess.CompletedProcess(args, 0)

        item = dict(name='qingluan-linux-x64', id=7)
        with tempfile.TemporaryDirectory() as tmp:
            run.side_effect = transfer
            path = candidate.download_archive(REPO, item, Path(tmp))
            self.assertEqual(path.read_bytes(), b'complete')
            sleep.assert_called_once()
            run.side_effect = None
            run.return_value = subprocess.CompletedProcess([], 1, stderr=b'HTTP 403')
            with self.assertRaises(RuntimeError):
                candidate.download_archive(REPO, item, Path(tmp))
            self.assertEqual(run.call_count, 3)

    def test_archives_cannot_come_from_another_run(self):
        origin = dict(id=123, head_sha=SOURCE, repository_id=1, head_repository_id=1)
        items = [dict(name='qingluan-' + target, expired=False, workflow_run=origin)
                 for target in candidate.TARGETS]
        result = dict(total_count=4, artifacts=items)
        candidate.check_archives(result, RUN)
        for change in [dict(expired=True), dict(name=items[1]['name']),
                       dict(workflow_run=dict(origin, id=124))]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                candidate.check_archives(dict(result, artifacts=[{**items[0], **change}, *items[1:]]), RUN)

    def verify(self, *, payload=b'fixture', sidecar=None, extra=False, corrupt=False, **fields):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            name = f'Qingluan-{VERSION}-linux-x64.tar.gz'
            sha = hashlib.sha256(b'fixture').hexdigest()
            manifest = dict(file=name, version=VERSION, source=SOURCE, target='linux-x64',
                            bytes=7, sha256=sha, bun='1.5.0', runId='123', runAttempt='1',
                            distributionSigned=False)
            archive = root / 'archive.zip'
            with zipfile.ZipFile(archive, 'w') as z:
                z.writestr(name, payload)
                z.writestr(name + '.sha256', sidecar or f'{sha}  {name}\n')
                z.writestr(name + '.manifest.json', json.dumps({**manifest, **fields}))
                if extra:
                    z.writestr('../unwanted', 'extra')
            item = dict(name='qingluan-linux-x64', size_in_bytes=archive.stat().st_size,
                        digest='sha256:' + ('0' * 64 if corrupt else candidate.digest(archive)))
            candidate.verify_archive(archive, item, RUN, VERSION, '1.5.0', root)

    def test_retry_allows_previous_success_but_rejects_mixed_and_corrupted_files(self):
        self.verify()
        for changes in [dict(source='b' * 40), dict(version='0.2.0'), dict(runId='222'),
                        dict(target='windows-x64'), dict(runAttempt='3'), dict(bun='1.0'),
                        dict(bytes=8), dict(file='other.exe'), dict(payload=b'changed'),
                        dict(sidecar='invalid'), dict(extra=True), dict(corrupt=True)]:
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                self.verify(**changes)


class PublishTests(unittest.TestCase):
    def test_version_specific_notes_and_notices_are_required(self):
        with tempfile.TemporaryDirectory() as tmp:
            self.addCleanup(os.chdir, Path.cwd())
            os.chdir(tmp)
            Path('CHANGELOG.md').write_text(f'## [{VERSION}] - 2026-12-23\n\n变化\n\n## [old]\n旧版')
            with self.assertRaisesRegex(ValueError, '第三方|缺少'):
                publish.release_inputs(VERSION)
            notices = Path('docs/releases') / VERSION / 'THIRD-PARTY-NOTICES.txt'
            notices.parent.mkdir(parents=True)
            notices.write_text('许可声明')
            self.assertEqual(publish.release_inputs(VERSION), ('变化', '许可声明'))
            with self.assertRaisesRegex(ValueError, 'CHANGELOG'):
                publish.release_inputs('0.1.1')

    def test_confirmation_and_channel(self):
        for channel in ['alpha', 'beta', 'rc']:
            tag = f'v1.2.0-{channel}.1'
            self.assertEqual(publish.release_info(tag[1:], tag), (tag, True))
        self.assertEqual(publish.release_info('0.2.0', 'v0.2.0'), ('v0.2.0', False))
        with self.assertRaises(ValueError):
            publish.release_info(VERSION, 'v0.1.0-alpha.2')
        with self.assertRaises(ValueError):
            publish.release_info('0.1.0-alpha.0', '')

    @patch('publish.api')
    def test_stale_approval_rejected_before_writes(self, api):
        api.return_value = {'object': {'sha': 'b' * 40}}
        with self.assertRaisesRegex(ValueError, 'main 已前进'):
            publish.check_source(SOURCE, '123', 2)
        api.side_effect = [{'object': {'sha': SOURCE}}, dict(RUN, run_attempt=3)]
        with self.assertRaisesRegex(ValueError, '重新运行'):
            publish.check_source(SOURCE, '123', 2)
        self.assertTrue(all(not call.kwargs for call in api.call_args_list))

    @patch('builtins.print')
    @patch('publish.publish')
    @patch('publish.download_candidate')
    @patch('publish.api')
    def test_default_is_read_only(self, api, download, promote, _print):
        env = dict(GITHUB_REPOSITORY=REPO, GITHUB_SHA=SOURCE, CANDIDATE_RUN_ID='123',
                   GITHUB_EVENT_NAME='workflow_dispatch', GITHUB_REF='refs/heads/main',
                   GITHUB_REF_PROTECTED='true')
        api.side_effect = [{'object': {'sha': SOURCE}}, {'object': {'sha': SOURCE}}, RUN]
        download.return_value = 2
        with patch.dict('os.environ', env, clear=True):
            publish.main()
        download.assert_called_once()
        promote.assert_not_called()
        with patch.dict('os.environ', dict(env, GITHUB_REF='refs/heads/other'), clear=True):
            with self.assertRaises(ValueError):
                publish.main()
        download.assert_called_once()

    def test_existing_assets_are_verified_not_overwritten(self):
        item = dict(name='one', state='uploaded', digest='sha256:a', size=10)
        files = {'one': (10, 'sha256:a'), 'two': (20, 'sha256:b')}
        self.assertEqual(publish.check_assets({'assets': [item]}, files), ['two'])
        for change in [dict(size=11), dict(digest='sha256:b'), dict(name='extra'), dict(state='open')]:
            with self.subTest(change=change), self.assertRaises(ValueError):
                publish.check_assets({'assets': [{**item, **change}]}, files)

    @patch('publish.api')
    def test_unrelated_tag_blocks_draft_creation(self, api):
        tag = 'v' + VERSION
        api.side_effect = [{'object': {'sha': SOURCE}}, RUN, [[]],
                           [{'ref': 'refs/tags/' + tag, 'object': {'sha': SOURCE}}]]
        with tempfile.TemporaryDirectory() as tmp:
            with self.assertRaisesRegex(ValueError, '不接管'):
                publish.publish(Path(tmp), dict(tag_name=tag, target_commitish=SOURCE), '123', 2)
        self.assertTrue(all('method' not in call.kwargs for call in api.call_args_list))

    @patch('builtins.print')
    @patch('publish.subprocess.run')
    @patch('publish.api')
    def test_promotion_and_retry_never_replace_a_tag_or_publish_partial_assets(self, api, upload, _print):
        expected = dict(tag_name='v'+VERSION, target_commitish=SOURCE, prerelease=True,
                        name='test', body='notes')
        draft = dict(expected, id=7, draft=True, assets=[])
        refs = []
        releases = []
        writes = []

        def request(path, *, method='GET', data=None, **kwargs):
            if method == 'GET':
                return {'git/ref/heads/main': {'object': {'sha': SOURCE}},
                        'actions/runs/123': RUN, 'releases?per_page=100': [releases],
                        'releases/7': draft, 'git/matching-refs/tags/v'+VERSION: refs}[path]
            writes.append((method, path))
            if path == 'releases':
                releases.append(draft)
                return draft
            if path == 'git/refs':
                refs.append(dict(ref=data['ref'], object={'sha': data['sha']}))
                return refs[0]
            self.assertEqual(data, dict(draft=False, prerelease=True, make_latest='false'))
            draft.update(data, html_url='fixture')
            return draft

        api.side_effect = request
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            package = root / 'package'
            package.write_bytes(b'fixture')
            with self.assertRaisesRegex(ValueError, '未全部上传'):
                publish.publish(root, expected, '123', 2)
            self.assertEqual(writes, [('POST', 'releases')])
            draft['assets'].append(dict(name=package.name, state='uploaded', size=7,
                                        digest='sha256:' + candidate.digest(package)))
            publish.publish(root, expected, '123', 2)
            self.assertEqual(writes[1:], [('POST', 'git/refs'), ('PATCH', 'releases/7')])
            upload.assert_called_once()
            with self.assertRaisesRegex(ValueError, '状态已变更'):
                publish.publish(root, expected, '123', 2)
            self.assertEqual(len(writes), 3)


if __name__ == '__main__':
    unittest.main()
