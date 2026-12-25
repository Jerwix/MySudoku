"""Run after `flutter build web`: drops what is not used and adds sw.js."""
import base64
import hashlib
import json
import shutil
from pathlib import Path

root = Path(__file__).parent.parent
web = root / 'build/web'

# web/flutter_bootstrap.js always picks canvaskit/canvaskit.js.
for p in (web / 'canvaskit').iterdir():
    if p.name not in ('canvaskit.js', 'canvaskit.wasm'):
        shutil.rmtree(p) if p.is_dir() else p.unlink()
for name in ('flutter_service_worker.js', 'flutter.js', 'flutter.js.map', 'sw.js'):
    (web / name).unlink(missing_ok=True)

files = {}
for p in sorted(web.rglob('*')):
    path = p.relative_to(web).as_posix()
    if p.is_file() and not path.endswith('NOTICES') and p.name[0] != '.':
        files[path] = base64.b64encode(hashlib.sha256(p.read_bytes()).digest()).decode()

listing = json.dumps(files, indent=2)
version = hashlib.sha256(listing.encode()).hexdigest()[:12]
sw = (root / 'tools/sw.js').read_text('utf8')
for old, new in [("VERSION = ''", f"VERSION = '{version}'"), ('FILES = {}', f'FILES = {listing}')]:
    assert sw.count(old) == 1
    sw = sw.replace(old, new)
(web / 'sw.js').write_text(sw, 'utf8', newline='\n')
print(f'{version}: {len(files)} files, {sum((web / f).stat().st_size for f in files) / 1e6:.1f} MB')
