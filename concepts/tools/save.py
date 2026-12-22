# usage: python3 save.py <evaluate_script output file> <out file>
# Decodes the data URL (image or video) that grab scripts return, checks it matches the extension and decodes.
import base64, re, subprocess, sys
from pathlib import Path

raw = open(sys.argv[1]).read()
out = Path(sys.argv[2])
m = re.search(r'data:([\w/+.-]+);base64,([A-Za-z0-9+/=]+)', raw)
assert m, 'no data URL in output: ' + raw[:300]
mime = m.group(1)
want = {'.png': 'image/', '.jpg': 'image/', '.mp4': 'video/'}[out.suffix]
assert mime.startswith(want), f'{mime} does not fit {out.name}'
out.parent.mkdir(parents=True, exist_ok=True)
tmp = out.with_suffix('.part' + out.suffix)
tmp.write_bytes(base64.b64decode(m.group(2)))
r = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'stream=codec_type,width,height', '-of', 'csv=p=0', tmp],
                   capture_output=True, text=True)
if r.returncode or not any(int(row.split(',')[1] or 0) > 0 for row in r.stdout.split() if row.startswith('video')):
    tmp.unlink()  # keep the old file; the new one is broken
    sys.exit(f'broken {mime}: {r.stderr[:300]}')
tmp.replace(out)
print(out, mime, out.stat().st_size, 'bytes', r.stdout.split())
