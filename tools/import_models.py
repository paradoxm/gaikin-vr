# Writes models/<name>.glb.import so each glTF material named X uses res://materials/X.tres.
import json, struct, sys, glob, os
for f in sorted(glob.glob('models/*.glb')):
    data = open(f, 'rb').read()
    ln = struct.unpack('<I', data[12:16])[0]
    names = [m['name'] for m in json.loads(data[20:20 + ln]).get('materials', [])]
    missing = [n for n in names if not os.path.exists('materials/%s.tres' % n)]
    assert not missing, (f, missing)
    subs = ',\n'.join('"%s": {\n"use_external/enabled": true,\n"use_external/path": "res://materials/%s.tres"\n}' % (n, n) for n in names)
    open(f + '.import', 'w').write('[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n[params]\n\n_subresources={\n"materials": {\n%s\n}\n}\n' % subs)
    print(os.path.basename(f), names)
