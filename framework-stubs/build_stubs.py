"""Build the manifest with argv lists. Compatible with Python 2.7 and 3."""
from __future__ import print_function
import json
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT = os.path.join(os.path.dirname(HERE), '.mavergreen-work', 'build', 'recaulk', 'out')


def definitions(listing):
    names = set()
    for line in listing.decode('utf-8', 'replace').splitlines():
        fields = line.split()
        if len(fields) >= 3 and fields[-2] in ('T', 'S', 'D', 'B'):
            names.add(fields[-1])
    return names


def archive(key):
    if key in ('recaulk', 'recaulk-objc'):
        prefix = os.environ.get('RECAULK_PREFIX', DEFAULT)
        path = os.path.join(prefix, 'lib', 'lib%s.a' % key) if prefix else ''
        hint = 'run sh build_recaulk.sh build at the repo root or set RECAULK_PREFIX'
    elif key == 'libc++':
        path = os.environ.get('LIBCXX_ARCHIVE', '')
        hint = 'set LIBCXX_ARCHIVE to a Mavericks-compatible libc++.a'
    else:
        path = os.path.join(HERE, '..', key)
        hint = 'check frameworks.json'
    if not os.path.isfile(path):
        sys.exit('Missing archive %s: %s' % (path or key, hint))
    return os.path.abspath(path)


def build(out, name, entry):
    kind = entry['kind']
    lib = entry.get('library', 'lib%sStub.dylib' % name)
    args = ['-dynamiclib', '-O2', '-o', os.path.join(out, lib),
            '-install_name', '@rpath/' + lib, '-Wno-deprecated-declarations']
    for flag in ('compatibility_version', 'current_version'):
        if entry.get(flag):
            args.extend(['-' + flag, entry[flag]])

    if kind == 'reexport':
        # Link through the umbrella when ld disallows direct subframework links.
        if entry.get('reexport_framework'):
            args.extend(['-Xlinker', '-reexport_framework', '-Xlinker', entry['reexport_framework']])
        else:
            args.extend(['-Xlinker', '-reexport_library', '-Xlinker', entry['reexport']])
        subprocess.check_call(['clang', '-x', 'c', '/dev/null'] + args)
        return

    source = entry.get('source', name + 'Stub.m')
    driver = 'clang'
    if source is not None:
        if source.endswith('.cpp'):
            driver = 'clang++'
            args.append('-std=c++11')
        elif source.endswith('.m') and entry.get('arc', True):
            args.append('-fobjc-arc')
        args.append(os.path.join(HERE, source))

    frameworks = entry.get('link_frameworks', ['Foundation'])
    if kind == 'wrapper':
        args.extend(['-Xlinker', '-reexport_library', '-Xlinker', entry['framework']])
        for original, alias in entry.get('alias_symbols', []):
            args.append('-Wl,-alias,%s,%s' % (original, alias))
        if entry.get('archive'):
            path = archive(entry['archive'])
            # Force every required name to resolve even with a stale archive.
            needed = set(entry['symbols'])
            if not entry.get('require_symbols'):
                have = definitions(subprocess.check_output(['nm', '-g', path]))
                needed.intersection_update(have)
            for symbol in sorted(needed):
                args.extend(['-u', symbol])
            args.append(path)
        if entry.get('recaulk_objc_roots'):
            # Pull in only the selected groups and keep their helpers private.
            for root in entry['recaulk_objc_roots']:
                args.extend(['-u', root])
            args.extend([archive('recaulk-objc'), '-Wl,-unexported_symbol,___recaulk_objc_*'])
        for extra in entry.get('extra_archives', []):
            args.append(archive(extra))
    elif entry.get('recaulk_constants'):
        # Generated classes stay local. Only the declared data comes from Recaulk.
        for symbol in entry['constants']:
            args.extend(['-u', symbol])
        args.append(archive('recaulk'))
    elif name == 'Network':
        frameworks = ['Foundation', 'SystemConfiguration']
    elif name == 'CryptoKit':
        frameworks = []
    for framework in frameworks:
        args.extend(['-framework', framework])
    for library in entry.get('link_libs', []):
        args.append('-l' + library)

    if entry.get('restrict_exports'):
        with tempfile.NamedTemporaryFile(dir=out) as exports:
            exports.write(('\n'.join(entry['symbols']) + '\n').encode('utf-8'))
            exports.flush()
            subprocess.check_call([driver] + args + ['-exported_symbols_list', exports.name])
    else:
        subprocess.check_call([driver] + args)


def main(out, names):
    with open(os.path.join(HERE, 'frameworks.json')) as f:
        spec = json.load(f)
    if not os.path.isdir(out):
        os.makedirs(out)
    for name in names or sorted(spec):
        if name not in spec:
            sys.exit('Unknown manifest entry: ' + name)
        build(os.path.abspath(out), name, spec[name])
        print('Built ' + name)


if __name__ == '__main__':
    if len(sys.argv) < 2 or not sys.argv[1]:
        sys.exit('usage: build_stubs.sh OUTDIR [name ...]')
    try:
        main(sys.argv[1], sys.argv[2:])
    except (OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
