"""Promote verified main artifacts. No artifact is executed or rebuilt here."""
import argparse
import os
import re
import subprocess
import tempfile
from pathlib import Path

from release_candidate import api, digest, download_candidate, require


def release_info(version, confirm):
    require(re.fullmatch(r'(?:0|[1-9][0-9]*)(?:\.(?:0|[1-9][0-9]*)){2}'
                         r'(?:-(?:alpha|beta|rc)\.[1-9][0-9]*)?', version), 'VERSION 格式错误')
    tag = 'v' + version
    require(not confirm or confirm == tag, '授权 Tag 和 VERSION 不一致')
    return tag, '-' in version


def release_inputs(version):
    sections = re.split(r'^## ', Path('CHANGELOG.md').read_text(), flags=re.M)
    entries = [s for s in sections if s.startswith(f'[{version}] - ')]
    require(len(entries) == 1, 'CHANGELOG 必须有唯一的当前版本记录')
    body = entries[0].partition('\n')[2].strip()
    require(body, '当前版本缺少发布说明')
    # 许可与重新链接材料由发布 PR 审查，不沿用旧版附件，不读取外部任意 URL。
    notices = Path('docs/releases') / version / 'THIRD-PARTY-NOTICES.txt'
    require(notices.is_file() and not notices.is_symlink(), f'缺少经审查的 {notices}')
    text = notices.read_text().strip()
    require(text, '第三方声明不能为空')
    return body, text


def release_notes(version, repo, source, run_id, attempt, output):
    body, text = release_inputs(version)
    filename = f'Qingluan-{version}-THIRD-PARTY-NOTICES.txt'
    (output / filename).write_text(text + f'\n\nSource: https://github.com/{repo}/tree/{source}\n')
    return (f'{body}\n\n[候选运行](https://github.com/{repo}/actions/runs/{run_id}) · '
            f'[源码](https://github.com/{repo}/tree/{source})\n\n'
            f'请一并下载第三方许可和重新链接说明：`{filename}`。\n\n'
            f'<!-- candidate:{run_id}:{attempt}:{source} -->')


def tag_target(tag):
    ref = 'refs/tags/' + tag
    refs = api('git/matching-refs/tags/' + tag)
    return next((item['object']['sha'] for item in refs if item['ref'] == ref), None)


def check_assets(release, files):
    remaining = dict(files)
    for asset in release['assets']:
        name = asset['name']
        require(name in remaining, f'未知或重复附件：{name}')
        size, sha = remaining.pop(name)
        require(asset['state'] == 'uploaded' and asset['size'] == size
                and asset['digest'] == sha, f'远端附件不一致，禁止覆盖：{name}')
    return sorted(remaining)


def check_release(release, expected, draft):
    require(release['draft'] is draft, 'Release 状态已变更，停止写入')
    for key, value in expected.items():
        require(release[key] == value, f'已有 Release 的 {key} 不一致，禁止覆盖')


def check_source(source, run_id, attempt):
    require(api('git/ref/heads/main')['object']['sha'] == source, 'main 已前进，请重新确认候选')
    run = api('actions/runs/' + run_id)
    require(run['run_attempt'] == attempt and run['status'] == 'completed'
            and run['conclusion'] == 'success' and run['head_sha'] == source,
            '候选已重新运行或不再有效')


def publish(output, expected, run_id, attempt):
    tag = expected['tag_name']
    source = expected['target_commitish']
    files = {p.name: (p.stat().st_size, 'sha256:' + digest(p)) for p in output.iterdir()}
    check_source(source, run_id, attempt)
    releases = api('releases?per_page=100', paginate=True)
    matches = [r for page in releases for r in page if r['tag_name'] == tag]
    require(len(matches) <= 1, '该版本存在多个 Release，须人工核对')
    if matches:
        draft = matches[0]
        check_release(draft, expected, True)
        require(tag_target(tag) in (None, source), 'Tag 与候选提交不一致')
    else:
        require(tag_target(tag) is None, 'Tag 已存在，不接管已有 Tag')
        draft = api('releases', method='POST', data={**expected, 'draft': True})
        check_release(draft, expected, True)
    path = f"releases/{draft['id']}"
    missing = check_assets(draft, files)
    if missing:
        # 不使用 --clobber，断点续传也只补缺失文件。
        subprocess.run(['gh', 'release', 'upload', tag, *(str(output / n) for n in missing)],
                       check=True)
    current = api(path)
    check_release(current, expected, True)
    require(not check_assets(current, files), '草稿附件未全部上传')
    check_source(source, run_id, attempt)
    if tag_target(tag) is None:
        api('git/refs', method='POST', data={'ref': 'refs/tags/' + tag, 'sha': source})
    require(tag_target(tag) == source, 'Tag 未指向已验收提交')
    released = api(path, method='PATCH', data={
        'draft': False, 'prerelease': expected['prerelease'],
        'make_latest': 'false' if expected['prerelease'] else 'true',
    })
    check_release(released, expected, False)
    require(not check_assets(released, files) and tag_target(tag) == source, '发布后核对失败')
    print(released['html_url'])


def main():
    repo = os.environ['GITHUB_REPOSITORY']
    source = os.environ['GITHUB_SHA']
    run_id = os.environ['CANDIDATE_RUN_ID']
    confirm = os.environ.get('CONFIRM_TAG', '')
    require(os.environ['GITHUB_EVENT_NAME'] == 'workflow_dispatch'
            and os.environ['GITHUB_REF'] == 'refs/heads/main'
            and os.environ['GITHUB_REF_PROTECTED'] == 'true', '只允许受保护的 main 手动触发')
    version = Path('VERSION').read_text().strip()
    tag, prerelease = release_info(version, confirm)
    if confirm:
        release_inputs(version)
    require(api('git/ref/heads/main')['object']['sha'] == source, '必须使用当前 main 提交')
    with tempfile.TemporaryDirectory() as temp:
        output = Path(temp) / 'assets'
        attempt = download_candidate(repo, source, run_id, version, output)
        if not confirm:
            check_source(source, run_id, attempt)
            print(f'{tag} 四架构候选核验通过。只读模式，不创建 Tag 或 Release。')
            return
        expected = dict(tag_name=tag, target_commitish=source, prerelease=prerelease,
                        name='青鸾 ' + version,
                        body=release_notes(version, repo, source, run_id, attempt, output))
        publish(output, expected, run_id, attempt)


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check-inputs', action='store_true')
    if parser.parse_args().check_inputs:
        version = Path('VERSION').read_text().strip()
        release_info(version, '')
        release_inputs(version)
    else:
        main()
