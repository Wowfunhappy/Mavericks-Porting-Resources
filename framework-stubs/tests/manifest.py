"""Check the manifest against a built library with Apple's command line tools."""
import json
import os
import subprocess
import sys

here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(here))


def read(*args):
    return subprocess.check_output(args).decode('utf-8')


def version(s):
    return tuple((list(map(int, s.split('.'))) + [0, 0])[:3])


def check(directory, name):
    with open(os.path.join(here, '..', 'frameworks.json')) as f:
        entry = json.load(f)[name]
    lib = entry['library']
    path = os.path.join(directory, lib)
    commands = read('otool', '-l', path).split('Load command ')
    identity, = [c for c in commands if 'cmd LC_ID_DYLIB' in c]
    assert 'name @rpath/' + lib + ' (offset' in identity, identity
    for key in ('compatibility', 'current'):
        actual = identity.split(key + ' version ')[1].split()[0]
        assert version(actual) == version(entry[key + '_version']), identity
    reexports = [c for c in commands if 'cmd LC_REEXPORT_DYLIB' in c]
    if entry['kind'] == 'stub':
        assert not reexports, reexports
    else:
        assert any('name ' + entry['framework'] + ' (offset' in c for c in reexports)
    exports = set(line.split()[-1] for line in read('nm', '-gU', path).splitlines()
                  if len(line.split()) >= 3)
    direct = set(entry['symbols'])
    if name == 'libobjc.A.dylib':
        # A second weak-reference table would not see releases in libobjc.
        direct -= {'_objc_' + op + 'Weak' for op in
                   ('copy', 'destroy', 'init', 'load', 'move', 'store')}
        direct.remove('_objc_loadWeakRetained')
    if name in ('AVFoundation', 'QuartzCore') or entry['kind'] == 'stub':
        direct.update(s.replace('_OBJC_CLASS_$_', '_OBJC_METACLASS_$_')
                      for s in entry['symbols'] if s.startswith('_OBJC_CLASS_$_'))
    if name == 'QuartzCore':
        # The hand-written wrapper also exports this helper and its two ivars.
        direct.update(('_OBJC_CLASS_$_EHLayerBacklinks', '_OBJC_METACLASS_$_EHLayerBacklinks',
                       '_OBJC_IVAR_$_EHLayerBacklinks._layers', '_OBJC_IVAR_$_EHLayerBacklinks._owner'))
    if name in ('AppKit', 'Foundation'):
        # The hand-written sources also export Objective-C classes and metaclasses.
        assert direct <= exports, direct - exports
        extras = exports - direct
        assert all(s.startswith(('_OBJC_CLASS_$_', '_OBJC_METACLASS_$_'))
                   for s in extras), extras
    else:
        assert exports == direct, exports ^ direct
    subprocess.check_call([os.path.join(directory, 'load'), path] + entry['symbols'])


if __name__ == '__main__':
    if sys.argv[1] == 'nm':
        from build_stubs import definitions
        assert definitions(b'0000 T _yes\n U _no\n0000 S _value\n') == {'_yes', '_value'}
    else:
        for key in sys.argv[2:]:
            check(sys.argv[1], key)
