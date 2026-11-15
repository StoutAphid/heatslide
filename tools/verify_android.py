"""Inspect the actual signed APK and reject leaked QA/player data."""
from pathlib import Path
import hashlib
import json
import os
import re
import struct
import subprocess
import xml.etree.ElementTree as ET
import zipfile

PROJECT = Path(__file__).resolve().parents[1]
TOOLS = PROJECT.parent / '.android-tools'
APK = PROJECT / 'exports/HEATSLIDE-test.apk'
ANDROID = '{http://schemas.android.com/apk/res/android}'


def main():
    ready = json.loads((TOOLS / 'ready.json').read_text(encoding='utf-8'))
    sdk, java = Path(ready['sdk']), Path(ready['java'])
    env = dict(os.environ, JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk))
    build = max((p for p in (sdk / 'build-tools').iterdir() if re.fullmatch(r'\d+\.\d+\.\d+', p.name)),
                key=lambda p: tuple(map(int, p.name.split('.'))))
    verified = subprocess.run([str(java / 'bin/java.exe'), '-jar', str(build / 'lib/apksigner.jar'),
                               'verify', '--verbose', str(APK)], capture_output=True, text=True, env=env, check=True)
    result = subprocess.run([str(sdk / 'cmdline-tools/latest/bin/apkanalyzer.bat'), 'manifest', 'print', str(APK)],
                            capture_output=True, text=True, encoding='utf-8', errors='replace', env=env, check=True)
    (PROJECT / 'qa/android-manifest.xml').write_text(result.stdout, encoding='utf-8')
    manifest = ET.fromstring(result.stdout)
    permissions = [node.get(ANDROID + 'name') for node in manifest.findall('uses-permission')]
    assert not permissions, 'Unexpected Android permissions: ' + str(permissions)
    assert manifest.get('package') == 'com.stoutaphid.heatslide'
    application = manifest.find('application')
    activity = application.find('activity')
    orientation = activity.get(ANDROID + 'screenOrientation')
    assert orientation in ('13', 'fullUser'), 'Android must allow both orientations and respect the device rotation setting: ' + str(orientation)
    changes = activity.get(ANDROID + 'configChanges', '')
    if changes.startswith('0x') or changes.isdigit():
        # apkanalyzer can render the bitmask numerically instead of enum names.
        flags = int(changes, 0)
        handles_rotation = flags & 0x0480 == 0x0480 # ORIENTATION | SCREEN_SIZE
    else:
        handles_rotation = 'orientation' in changes and 'screenSize' in changes
    assert handles_rotation, 'Rotation must preserve the running game activity'
    assert application.get(ANDROID + 'allowBackup') == 'false'
    assert application.get(ANDROID + 'isGame') == 'true' and application.get(ANDROID + 'appCategory') == '0'
    with zipfile.ZipFile(APK) as archive:
        names = archive.namelist()
        prefixes = tuple('assets/' + p + '/' for p in ('qa', 'tests', 'tools', 'export_templates', 'exports'))
        private = [n for n in names if n.startswith(prefixes) or n.endswith('.keystore')
                   or n.endswith(('heatslide_v1.cfg', 'export_credentials.cfg', 'debug-credentials.json'))]
        private += [n for n in names if '/playtest/' in n or n.endswith('journal.jsonl')
                    or 'playtest-log-fixture-' in n or 'playtest-native-fixture-' in n
                    or 'HEATSLIDE-playtest-' in n]
        assert not private, 'Nonshipping data included: ' + str(private)
        assert 'assets/assets/fonts/OFL.txt' in names and 'assets/THIRD_PARTY_NOTICES.md' in names
        obsolete_car_art = tuple('assets/assets/cars/' + folder + '/'
                                 for folder in ('finished', 'livery', 'paint', 'trim'))
        assert not any(name.startswith(obsolete_car_art) for name in names), 'Retired stacked car art included'
        liveries = [f'{car}_{slot}' for car in ('volt', 'vanta', 'rift', 'axis', 'wraith', 'apex')
                    for slot in range(3)]
        for livery in liveries:
            mapping = f'assets/assets/cars/lab/{livery}.svg.import'
            assert mapping in names, 'Missing Livery Lab sprite: ' + livery
            targets = re.findall(r'path(?:\.\w+)?="res://([^"]+)"', archive.read(mapping).decode('utf-8'))
            assert targets and all('assets/' + target in names for target in targets), 'Unresolved livery sprite: ' + livery
        environments = sorted(p.stem for p in (PROJECT / 'environments').glob('*.tres'))
        assert len(environments) == 7, 'Expected the complete seven-environment lineup'
        for theme in environments:
            definition = 'assets/environments/' + theme + '.tres.remap'
            preview = 'assets/assets/environment_previews/' + theme + '.png.import'
            assert definition in names and preview in names, 'Missing map definition/preview: ' + theme
            for mapping in (definition, preview):
                text = archive.read(mapping).decode('utf-8')
                targets = re.findall(r'path(?:\.\w+)?="res://([^"]+)"', text)
                assert targets, 'Missing exported map resource target: ' + mapping
                assert all('assets/' + target in names for target in targets), 'Unresolved packaged map resource: ' + mapping
        arm64 = [n for n in names if n.startswith('lib/arm64-v8a/') and n.endswith('.so')]
        assert arm64, 'Missing Pixel-compatible arm64 libraries'
        alignments = {}
        for name in arm64:
            data = archive.read(name)
            header = struct.unpack_from('<HHIQQQIHHHHHH', data, 16)
            loads = []
            for i in range(header[9]):
                segment = struct.unpack_from('<IIQQQQQQ', data, header[4] + header[8] * i)
                if segment[0] == 1: loads.append(segment[7])
            assert loads and min(loads) >= 16384, 'arm64 library is not 16 KB-page compatible: ' + name
            alignments[name] = loads
        architectures = sorted({n.split('/')[1] for n in names if n.startswith('lib/')})
    sdk_info = manifest.find('uses-sdk')
    digest = hashlib.sha256(APK.read_bytes()).hexdigest()
    report = {'apk': str(APK), 'bytes': APK.stat().st_size, 'sha256': digest,
              'package': manifest.get('package'), 'version': manifest.get(ANDROID + 'versionName'),
              'minimum_sdk': sdk_info.get(ANDROID + 'minSdkVersion'), 'target_sdk': sdk_info.get(ANDROID + 'targetSdkVersion'),
              'orientation': orientation, 'configuration_changes': changes,
              'permissions': permissions, 'architectures': architectures, 'arm64_page_alignments': alignments,
              'signature_verification': verified.stdout.strip(), 'qa_or_profile_data': private,
              'environments': environments, 'liveries': liveries,
              'debuggable': application.get(ANDROID + 'debuggable') == 'true',
              'playtest_release_guard': 'OS.is_debug_build()' in (PROJECT / 'scripts/playtest_log.gd').read_text(encoding='utf-8')}
    (PROJECT / 'qa/android-build-verification.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    APK.with_suffix('.apk.sha256').write_text(digest + '  ' + APK.name + '\n', encoding='utf-8')
    print('APK verified: signed, sensor portrait/landscape rotation, arm64/16 KB compatible, no permissions, QA or player profiles.')


if __name__ == '__main__': main()
