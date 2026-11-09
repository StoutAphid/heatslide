"""Install portable official Android build dependencies next to the project.

No global Java/SDK settings are changed. SDK/JDK archives are checksum-verified;
Godot Android templates are extracted with ZIP CRC validation from the official
matching release using HTTP ranges instead of downloading unrelated platforms.
"""
from pathlib import Path
import concurrent.futures
import hashlib
import io
import json
import os
import subprocess
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

PROJECT = Path(__file__).resolve().parents[1]
ROOT = PROJECT.parent / '.android-tools'
SDK = ROOT / 'sdk'
HEADERS = {'User-Agent': 'HEATSLIDE-local-Android-build'}
VERSION = '4.7.2-stable'


def request(url, **kwargs):
    return urllib.request.urlopen(urllib.request.Request(url, headers=HEADERS, **kwargs), timeout=120)


def download(item):
    name, url, algorithm, checksum = item
    path = ROOT / 'downloads' / name
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and hashlib.new(algorithm, path.read_bytes()).hexdigest() == checksum:
        print('Cached:', name, flush=True)
        return path
    print('Downloading:', name, flush=True)
    temporary = path.with_suffix(path.suffix + '.part')
    digest = hashlib.new(algorithm)
    with request(url) as response, temporary.open('wb') as output:
        while block := response.read(1024 * 1024):
            output.write(block)
            digest.update(block)
    if digest.hexdigest() != checksum:
        raise RuntimeError('Checksum mismatch: ' + name)
    temporary.replace(path)
    print('Verified:', name, flush=True)
    return path


def unpack(path, target, strip_root=False):
    target.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(path) as archive:
        for info in archive.infolist():
            parts = Path(info.filename).parts
            if strip_root: parts = parts[1:]
            if not parts: continue
            destination = target.joinpath(*parts).resolve()
            if not destination.is_relative_to(target.resolve()):
                raise RuntimeError('Unsafe ZIP entry')
            if info.is_dir():
                destination.mkdir(parents=True, exist_ok=True)
            else:
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(archive.read(info))


class RemoteZip(io.RawIOBase):
    def __init__(self, url, size):
        self.url, self.size, self.position = url, size, 0

    def seekable(self): return True
    def readable(self): return True
    def tell(self): return self.position

    def seek(self, offset, whence=0):
        self.position = offset if whence == 0 else (self.position + offset if whence == 1 else self.size + offset)
        return self.position

    def read(self, amount=-1):
        amount = self.size - self.position if amount < 0 else min(amount, self.size - self.position)
        if amount <= 0: return b''
        start = self.position
        headers = dict(HEADERS, Range=f'bytes={start}-{start + amount - 1}')
        with urllib.request.urlopen(urllib.request.Request(self.url, headers=headers), timeout=180) as response:
            if response.status != 206:
                raise RuntimeError('Official template host did not honour range download')
            data = response.read()
        if len(data) != amount: raise RuntimeError('Incomplete template range')
        self.position += len(data)
        return data


def templates():
    target = ROOT / 'templates' / VERSION
    target.mkdir(parents=True, exist_ok=True)
    if all((target / name).exists() for name in ('android_debug.apk', 'android_release.apk')):
        print('Android templates already present.', flush=True)
        return
    with request('https://api.github.com/repos/godotengine/godot-builds/releases/tags/' + VERSION) as response:
        release = json.load(response)
    asset = next(a for a in release['assets'] if a['name'] == 'Godot_v' + VERSION + '_export_templates.tpz')
    print('Extracting matching official Android templates...', flush=True)
    checksums = {}
    with zipfile.ZipFile(RemoteZip(asset['browser_download_url'], asset['size'])) as archive:
        for name in ('android_debug.apk', 'android_release.apk'):
            entry = next(i for i in archive.infolist() if i.filename.endswith('/' + name))
            data = archive.read(entry) # ZipFile verifies uncompressed CRC.
            with zipfile.ZipFile(io.BytesIO(data)) as apk:
                bad = apk.testzip()
                if bad: raise RuntimeError('Damaged official template entry: ' + bad)
            (target / name).write_bytes(data)
            checksums[name] = hashlib.sha256(data).hexdigest()
            print('Verified Android template:', name, len(data), 'bytes', flush=True)
    (target / 'source.json').write_text(json.dumps({'release': VERSION, 'source': asset['browser_download_url'], 'sha256': checksums}, indent=2), encoding='utf-8')


def main():
    ROOT.mkdir(parents=True, exist_ok=True)
    with request('https://api.adoptium.net/v3/assets/latest/17/hotspot?architecture=x64&image_type=jdk&os=windows&vendor=eclipse') as response:
        package = json.load(response)[0]['binary']['package']
    items = [('jdk.zip', package['link'], 'sha256', package['checksum'])]
    with request('https://dl.google.com/android/repository/repository2-1.xml') as response:
        repository = ET.fromstring(response.read())
    selected = {'platform-tools': ('platform-tools.zip', SDK, False),
                'build-tools;36.0.0': ('build-tools.zip', SDK / 'build-tools/36.0.0', True),
                'platforms;android-36': ('platform.zip', SDK / 'platforms/android-36', True),
                'cmdline-tools;latest': ('command-tools.zip', SDK / 'cmdline-tools/latest', True)}
    destinations = {'jdk.zip': (ROOT / 'jdk', True)}
    for node in repository.findall('remotePackage'):
        key = node.attrib['path']
        if key not in selected: continue
        for archive in node.findall('./archives/archive'):
            if archive.findtext('host-os') not in (None, 'windows'): continue
            complete = archive.find('complete')
            url = complete.findtext('url')
            if key == 'platforms;android-36' and ('ext' in url or not url.startswith('platform-36_r')): continue
            name, destination, strip = selected[key]
            items.append((name, 'https://dl.google.com/android/repository/' + url, 'sha1', complete.findtext('checksum')))
            destinations[name] = (destination, strip)
    if len(items) != 5: raise RuntimeError('Official SDK metadata did not contain all required packages')
    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        template_work = pool.submit(templates)
        downloads = [pool.submit(download, item) for item in items]
        for future in downloads:
            path = future.result()
            destination, strip = destinations[path.name]
            unpack(path, destination, strip)
            print('Installed portable package:', path.name, flush=True)
        template_work.result()
    environment = dict(os.environ, JAVA_HOME=str(ROOT / 'jdk'), ANDROID_HOME=str(SDK), ANDROID_SDK_ROOT=str(SDK))
    manager = SDK / 'cmdline-tools/latest/bin/sdkmanager.bat'
    # Show the SDK terms and let the person running setup decide.
    subprocess.run([str(manager), '--sdk_root=' + str(SDK), '--licenses'], env=environment, check=True)
    (ROOT / 'ready.json').write_text(json.dumps({'java': str(ROOT / 'jdk'), 'sdk': str(SDK), 'templates': str(ROOT / 'templates' / VERSION)}, indent=2), encoding='utf-8')
    print('Portable Android dependencies are ready.', flush=True)


if __name__ == '__main__': main()
