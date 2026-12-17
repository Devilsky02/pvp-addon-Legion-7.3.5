"""Validate Legion addons without redistributing client files."""
import argparse
import collections
import hashlib
import json
import pathlib
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
ADDONS = ('ATT', 'BigDebuffs', 'FrameSort', 'OmniBar', 'sArena')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--luac', default='luac5.1')
    parser.add_argument('--package', type=pathlib.Path)
    parser.add_argument('--source-revision', help='Full Git commit SHA of the checked-out source')
    args = parser.parse_args()
    if args.source_revision and not re.fullmatch(r'[0-9a-f]{40}', args.source_revision):
        parser.error('--source-revision must be a full lowercase Git SHA')
    errors, counts = [], collections.Counter()
    graph = {}
    load_graph = collections.defaultdict(set)
    addon_files = {}
    addon_versions = {}
    version = subprocess.run([args.luac, '-v'], capture_output=True, text=True, check=True)
    assert 'Lua 5.1.5' in version.stdout + version.stderr, 'Lua 5.1.5 is required'

    def compile_lua(path, label):
        p = subprocess.run([args.luac, '-p', str(path)], capture_output=True, text=True)
        if p.returncode:
            errors.append(f'{label}: {p.stderr.strip()}')

    def reference(source, value):
        counts['references'] += 1
        target = (source.parent / value.replace('\\', '/')).resolve()
        if not target.is_relative_to(ROOT / source.relative_to(ROOT).parts[0]) or not target.is_file():
            errors.append(f'{source.relative_to(ROOT)}: missing/unsafe reference {value}')
        else:
            load_graph[source].add(target)

    with tempfile.TemporaryDirectory() as temp:
        snippet = pathlib.Path(temp) / 'snippet.lua'
        for name in ADDONS:
            folder = ROOT / name
            toc = folder / (name + '.toc')
            graph[name] = set()
            addon_files[name] = []
            fields = {}
            for line in toc.read_text(encoding='utf-8-sig').splitlines():
                if line.startswith('##') and ':' in line:
                    key, value = line[2:].split(':', 1)
                    fields[key.strip().lower()] = value.strip()
                elif line.strip() and not line.lstrip().startswith('#'):
                    reference(toc, line.strip())
            counts['toc'] += 1
            addon_versions[name] = fields.get('version')
            if not addon_versions[name]:
                errors.append(f'{name}: Version metadata missing')
            # Preserve restored upstream notices in the corresponding ZIP.
            required_notices = {
                'sArena': ('LICENSE.txt', 'Ace3/LICENSE.txt'),
                'BigDebuffs': ('libs/LICENSE-Ace3.txt',),
                'OmniBar': ('libs/LICENSE-Ace3.txt',),
            }
            for notice in required_notices.get(name, ()):
                path = folder / notice
                if not path.is_file() or not path.read_text(encoding='utf-8').strip():
                    errors.append(f'{name}: missing upstream notice {notice}')
            if fields.get('interface') != '70300':
                errors.append(f'{name}: Interface must be 70300')
            for key in ('dependencies', 'requireddeps', 'deps', 'optionaldeps'):
                for dep in re.split(r'[,\s]+', fields.get(key, '')):
                    if dep in ADDONS:
                        graph[name].add(dep)
                    elif dep and key != 'optionaldeps':
                        errors.append(f'{name}: external required dependency {dep}')
            for file in sorted(folder.rglob('*')):
                if not file.is_file():
                    continue
                if file.is_symlink():
                    errors.append(f'{file.relative_to(ROOT)}: symlink is not allowed in addon packages')
                    continue
                addon_files[name].append(file)
                counts['files'] += 1
                if file.suffix.lower() == '.lua':
                    counts['lua'] += 1
                    compile_lua(file, file.relative_to(ROOT))
                elif file.suffix.lower() == '.xml':
                    counts['xml'] += 1
                    try:
                        root = ET.parse(file).getroot()
                    except ET.ParseError as exc:
                        errors.append(f'{file.relative_to(ROOT)}: {exc}')
                        continue
                    for elem in root.iter():
                        tag = elem.tag.rsplit('}', 1)[-1]
                        if tag in ('Script', 'Include') and elem.get('file'):
                            reference(file, elem.get('file'))
                        if (tag.startswith('On') or tag in ('Binding', 'Script')) and (elem.text or '').strip():
                            counts['inline_lua'] += 1
                            snippet.write_text('return function(self, ...)\n' + elem.text + '\nend\n', encoding='utf-8')
                            compile_lua(snippet, f'{file.relative_to(ROOT)}:{tag}')
            # Bindings.xml is loaded automatically by the client, not through TOC.
            roots = [toc]
            bindings = folder / 'Bindings.xml'
            if bindings.is_file():
                roots.append(bindings)
            reachable = set()
            pending = roots[:]
            while pending:
                current = pending.pop()
                if current in reachable:
                    continue
                reachable.add(current)
                pending.extend(load_graph[current] - reachable)
            unreferenced = [file.relative_to(ROOT).as_posix() for file in addon_files[name]
                            if file.suffix.lower() in ('.lua', '.xml') and file not in reachable]
            counts['unreferenced_scripts'] += len(unreferenced)
            for path in unreferenced:
                print(f'  Review unreferenced Lua/XML (not deleted): {path}')
            print(f'{name}: {fields.get("version")} | Interface {fields.get("interface")} | internal deps {sorted(graph[name])}')

    def visit(node, stack):
        if node in stack:
            errors.append('Dependency cycle: ' + ' -> '.join(stack + [node]))
            return
        for dep in graph[node]:
            visit(dep, stack + [node])

    for node in ADDONS:
        visit(node, [])
    print(dict(counts))
    if errors:
        raise SystemExit('\n'.join(errors))
    if args.package:
        destination = args.package.resolve()
        if any(destination.is_relative_to(ROOT / name) for name in ADDONS):
            raise SystemExit('Package output must be outside all addon folders')
        destination.mkdir(parents=True, exist_ok=True)
        packages = []
        for name in ADDONS:
            target = destination / f'{name}-Legion.zip'
            expected = [path.relative_to(ROOT).as_posix() for path in addon_files[name]]
            with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as archive:
                for path in addon_files[name]:
                    # Fixed timestamps and permissions: independent of checkout mtime.
                    info = zipfile.ZipInfo(path.relative_to(ROOT).as_posix(), (1980, 1, 1, 0, 0, 0))
                    info.create_system = 3
                    info.external_attr = 0o100644 << 16
                    archive.writestr(info, path.read_bytes(), compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)
            with zipfile.ZipFile(target) as archive:
                if archive.namelist() != expected or archive.testzip() is not None:
                    raise SystemExit(f'{target.name}: archive contents failed validation')
                if f'{name}/{name}.toc' not in expected:
                    raise SystemExit(f'{target.name}: addon TOC missing')
            digest = hashlib.sha256(target.read_bytes()).hexdigest()
            packages.append(dict(addon=name, version=addon_versions[name], file=target.name,
                                 files=len(expected), bytes=target.stat().st_size, sha256=digest))
            print(f'Package verified: {target.name} ({len(expected)} files) SHA256 {digest}')
        manifest = dict(client='7.3.5', interface=70300, source_revision=args.source_revision,
                        channel='release-candidate', packages=packages)
        (destination / 'manifest.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
        (destination / 'SHA256SUMS').write_text(''.join(f"{p['sha256']}  {p['file']}\n" for p in packages), encoding='ascii')
    print('Static checks passed (not a WoW API or taint simulation).')


if __name__ == '__main__':
    main()
