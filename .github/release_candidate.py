"""Read-only verification of the four archives from one trusted main run."""
import hashlib
import json
import re
import shutil
import stat
import subprocess
import time
import zipfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TARGETS = {
    'linux-x64': ('Runtime and Client checks', 'linux-x64.tar.gz'),
    'windows-x64': ('Desktop (windows)', 'x64-setup.exe'),
    'macos-arm64': ('Desktop (macos)', 'macos-arm64.dmg'),
    'macos-x64': ('Desktop (macos-intel)', 'macos-x64.dmg'),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def digest(path):
    sha = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            sha.update(chunk)
    return sha.hexdigest()


def api(path, *, method='GET', data=None, paginate=False):
    args = ['gh', 'api', '-X', method, 'repos/{owner}/{repo}/' + path]
    if paginate:
        args.extend(['--paginate', '--slurp'])
    if data is not None:
        args.extend(['--input', '-'])
    payload = None if data is None else json.dumps(data).encode()
    return json.loads(subprocess.check_output(args, input=payload))


def check_run(run, jobs, repo, source):
    require(run['repository']['full_name'] == repo and not run['repository']['private']
            and run['head_repository']['full_name'] == repo
            and run['head_branch'] == 'main' and run['head_sha'] == source,
            '候选必须来自本公开仓库当前 main 提交')
    require(run['status'] == 'completed' and run['conclusion'] == 'success',
            '候选运行未成功完成')
    workflows = {
        ('push', '.github/workflows/ci.yml'): '',
        ('workflow_dispatch', '.github/workflows/release.yml'): 'build / ',
    }
    prefix = workflows.get((run['event'], run['path']))
    require(prefix is not None, '不接受 PR、普通手动 CI 或其他工作流的产物')
    required = {'CI scope', *(name for name, _ in TARGETS.values())}
    for name in required:
        matched = [job for job in jobs if job['name'] == prefix + name]
        require(len(matched) == 1 and matched[0]['conclusion'] == 'success',
                f'缺少唯一成功的检查：{name}')
        if name != 'CI scope':
            platform = 'Linux' if name == 'Runtime and Client checks' else 'desktop'
            require(any(step['name'] == f'Archive verified {platform} candidate'
                        and step['conclusion'] == 'success' for step in matched[0]['steps']),
                    f'{name} 未实际归档候选')


def check_archives(result, run):
    expected = {'qingluan-' + target for target in TARGETS}
    items = result['artifacts']
    require(result['total_count'] == len(items) == len(expected)
            and {a['name'] for a in items} == expected, '四架构归档缺失、重名或含额外归档')
    for item in items:
        origin = item['workflow_run']
        require(not item['expired'] and origin['id'] == run['id']
                and origin['head_sha'] == run['head_sha']
                and origin['repository_id'] == origin['head_repository_id'] == run['repository']['id'],
                f"归档过期或来源错误：{item['name']}")
    return items


def verify_archive(archive, item, run, version, bun, output):
    target = item['name'].removeprefix('qingluan-')
    name = f'Qingluan-{version}-{TARGETS[target][1]}'
    files = [name, name + '.sha256', name + '.manifest.json']
    require(archive.stat().st_size == item['size_in_bytes']
            and 'sha256:' + digest(archive) == item['digest'], f'{target} 归档摘要或大小错误')
    # 只按白名单读取普通文件，不运行、不直接解压归档中的路径。
    with zipfile.ZipFile(archive) as package:
        require(sorted(package.namelist()) == sorted(files), f'{target} 文件集合错误')
        for filename in files:
            info = package.getinfo(filename)
            require(stat.S_IFMT(info.external_attr >> 16) in (0, stat.S_IFREG), '不接受链接或特殊文件')
            with package.open(info) as src, (output / filename).open('xb') as dst:
                shutil.copyfileobj(src, dst)
    binary, checksum, manifest = [output / filename for filename in files]
    actual = json.loads(manifest.read_text())
    sha = digest(binary)
    expected = dict(version=version, source=run['head_sha'], target=target, file=name,
                    bytes=binary.stat().st_size, sha256=sha, bun=bun, runId=str(run['id']))
    require(expected['bytes'] > 0, f'{name} 是空文件')
    for field, value in expected.items():
        require(actual.get(field) == value, f'{name} 清单字段错误：{field}')
    # 只重跑失败作业时，成功架构的原始产物仍属于同一次运行。
    attempt = actual.get('runAttempt')
    require(isinstance(attempt, str) and re.fullmatch(r'[1-9][0-9]*', attempt)
            and int(attempt) <= run['run_attempt'], f'{name} 尝试次数错误')
    require(actual.get('distributionSigned') is False, f'{name} 签名状态与当前打包流程不符')
    require(checksum.read_text().rstrip('\n') == f'{sha}  {name}', f'{name} 校验文件错误')
    print(f'{sha}  {name}  (attempt {attempt})')


def download_archive(repo, item, directory):
    path = directory / (item['name'] + '.zip')
    endpoint = f"repos/{repo}/actions/artifacts/{item['id']}/zip"
    # 下载途中遇到过 EOF；仅重试中断的只读下载，不重试数据校验或写操作。
    for attempt in range(2):
        with path.open('wb') as stream:
            result = subprocess.run(['gh', 'api', endpoint], stdout=stream, stderr=subprocess.PIPE)
        if result.returncode == 0:
            return path
        if attempt or b'EOF' not in result.stderr:
            raise RuntimeError(f"{item['name']} 下载失败，gh 退出码 {result.returncode}")
        print(f"{item['name']} 下载中断，将重试一次")
        time.sleep(2)


def download_candidate(repo, source, run_id, version, output):
    require(re.fullmatch(r'[1-9][0-9]*', run_id), '运行编号必须为正整数')
    path = f'actions/runs/{run_id}'
    run = api(path)
    require(str(run['id']) == run_id, '运行编号不匹配')
    check_run(run, api(path + '/jobs?per_page=100')['jobs'], repo, source)
    items = check_archives(api(path + '/artifacts?per_page=100'), run)
    bun = json.loads(Path('apps/runtime/package.json').read_text())['engines']['bun']
    output.mkdir()
    with ThreadPoolExecutor(max_workers=len(TARGETS)) as pool:
        downloads = [(item, pool.submit(download_archive, repo, item, output.parent))
                     for item in items]
        for item, download in downloads:
            verify_archive(download.result(), item, run, version, bun, output)
    return run['run_attempt']
