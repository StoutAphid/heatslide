"""Inspect the actual signed APK and reject leaked QA/player data."""
from pathlib import Path
import argparse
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
ANDROID = '{http://schemas.android.com/apk/res/android}'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--flavor', choices=('offline', 'preview', 'google-demo', 'playtest'), default='offline')
    parser.add_argument('--folder', type=Path, default=PROJECT / 'exports')
    args = parser.parse_args()
    flavor = args.flavor
    playtest = flavor == 'playtest'
    demo = flavor in ('google-demo', 'playtest')
    apk = args.folder / {
        'offline': 'HEATSLIDE-test.apk',
        'preview': 'HEATSLIDE-commerce-preview.apk',
        'google-demo': 'HEATSLIDE-google-demo.apk',
        'playtest': 'HEATSLIDE-playtest.apk',
    }[flavor]
    report_name = 'android' if flavor == 'offline' else 'android-' + flavor
    if args.folder != PROJECT / 'exports': report_name += '-fixture'
    ready = json.loads((TOOLS / 'ready.json').read_text(encoding='utf-8'))
    sdk, java = Path(ready['sdk']), Path(ready['java'])
    env = dict(os.environ, JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk))
    build = max((p for p in (sdk / 'build-tools').iterdir() if re.fullmatch(r'\d+\.\d+\.\d+', p.name)),
                key=lambda p: tuple(map(int, p.name.split('.'))))
    verified = subprocess.run([str(java / 'bin/java.exe'), '-jar', str(build / 'lib/apksigner.jar'),
                               'verify', '--verbose', str(apk)], capture_output=True, text=True, env=env, check=True)
    result = subprocess.run([str(sdk / 'cmdline-tools/latest/bin/apkanalyzer.bat'), 'manifest', 'print', str(apk)],
                            capture_output=True, text=True, encoding='utf-8', errors='replace', env=env, check=True)
    (PROJECT / f'qa/{report_name}-manifest.xml').write_text(result.stdout, encoding='utf-8')
    manifest = ET.fromstring(result.stdout)
    permissions = [node.get(ANDROID + 'name') for node in manifest.findall('uses-permission')]
    assert manifest.get('package') == 'com.stoutaphid.heatslide'
    application = manifest.find('application')
    metadata = {tag.get(ANDROID + 'name'): tag.get(ANDROID + 'value') for tag in application.findall('meta-data')}
    app_id = 'com.google.android.gms.ads.APPLICATION_ID'
    plugin_id = 'org.godotengine.plugin.v2.HeatslideDemoAds'
    analytics_id = 'org.godotengine.plugin.v2.HeatslideAnalytics'
    reminders_id = 'org.godotengine.plugin.v2.HeatslideReminders'
    receiver = next((tag for tag in application.findall('receiver')
                     if tag.get(ANDROID + 'name') == 'com.godot.game.ReminderReceiver'), None)
    reminder_permissions = {'android.permission.POST_NOTIFICATIONS', 'android.permission.RECEIVE_BOOT_COMPLETED'}
    if playtest:
        from prepare_android_demo import PRIVACY_FLAGS
        assert metadata.get(analytics_id) == 'com.godot.game.HeatslideAnalytics', 'Missing analytics bridge'
        for flag in PRIVACY_FLAGS:
            assert metadata.get(flag) == 'false', 'Missing privacy default: ' + flag
        assert 'com.google.firebase.provider.FirebaseInitProvider' in result.stdout, 'Missing Firebase initialization'
        assert metadata.get(reminders_id) == 'com.godot.game.HeatslideReminders', 'Missing reminder bridge'
        assert receiver is not None and receiver.get(ANDROID + 'exported') == 'false', 'Receiver must be private'
        assert receiver.get(ANDROID + 'enabled') == 'false', 'Reminder receiver must be off until opt-in'
        assert reminder_permissions <= set(permissions), 'Missing local reminder permissions'
    else:
        assert analytics_id not in metadata and 'FirebaseInitProvider' not in result.stdout, 'Unexpected Firebase SDK'
        assert reminders_id not in metadata and receiver is None, 'Unexpected reminder plugin'
    if demo:
        assert metadata.get(app_id) == 'ca-app-pub-3940256099942544~3347511713', 'Only the Google demo app ID is allowed'
        assert metadata.get(plugin_id) == 'com.godot.game.HeatslideDemoAds', 'Missing demo plugin'
        assert application.get(ANDROID + 'debuggable') == 'true', 'Google demo APK must be debug-only'
        allowed_permissions = {
            'android.permission.INTERNET',
            'android.permission.ACCESS_NETWORK_STATE',
            'android.permission.WAKE_LOCK',
            'com.stoutaphid.heatslide.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
        }
        if playtest: allowed_permissions.update(reminder_permissions)
        assert 'android.permission.INTERNET' in permissions
        assert set(permissions) <= allowed_permissions, 'Unexpected demo APK permissions: ' + str(permissions)
    else:
        assert not permissions, 'Unexpected Android permissions: ' + str(permissions)
        assert app_id not in metadata and plugin_id not in metadata, 'Ad SDK leaked into offline export'
    activity = next(node for node in application.findall('activity')
                    if node.get(ANDROID + 'name', '').endswith('.GodotApp'))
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
    subprocess.run([str(build / 'zipalign.exe'), '-c', '-P', '16', '4', str(apk)], env=env, check=True)
    with zipfile.ZipFile(apk) as archive:
        names = archive.namelist()
        config = archive.read('assets/project.binary')
        assert (b'commerce_preview' in config) == (flavor != 'offline'), 'Incorrect commerce feature'
        assert (b'google_demo_ads' in config) == demo, 'Incorrect demo ad feature'
        assert (b'playtest_analytics' in config) == playtest, 'Incorrect analytics feature'
        assert (b'local_reminders' in config) == playtest, 'Incorrect local reminders feature'
        if playtest:
            from prepare_android_demo import checked_config
            source = Path(env.get('HEATSLIDE_PLAYTEST_CONFIG', PROJECT / 'backups/google-services.json'))
            data = checked_config(source, args.folder != PROJECT / 'exports' and env.get('HEATSLIDE_CONFIG_FIXTURE') == '1')
            client = next(c for c in data['client'] if
                          c['client_info']['android_client_info']['package_name'] == manifest.get('package'))
            resources = archive.read('resources.arsc')
            for value in (data['project_info']['project_id'], client['client_info']['mobilesdk_app_id'],
                          client['api_key'][0]['current_key'], 'ic_heatslide_reminder'):
                assert value.encode() in resources or value.encode('utf-16le') in resources, 'Missing playtest resource'
            print('Verified Android client, Firebase project resources, consent defaults and private reminder receiver.')
        demo_ad_unit = b'ca-app-pub-3940256099942544/5224354917'
        dex = [name for name in names if name.startswith('classes') and name.endswith('.dex')]
        assert any(demo_ad_unit in archive.read(name) for name in dex) == demo, 'Wrong demo ad build'
        assert any(b'Lcom/godot/game/HeatslideAnalytics;' in archive.read(name) for name in dex) == playtest
        assert any(b'Lcom/godot/game/HeatslideReminders;' in archive.read(name) for name in dex) == playtest
        prefixes = tuple('assets/' + p + '/' for p in ('qa', 'tests', 'tools', 'mockups', 'export_templates', 'exports'))
        private = [n for n in names if n.startswith(prefixes) or n.endswith('.keystore')
                   or 'google-services' in n or 'firebase-adminsdk' in n
                   or n.endswith(('heatslide_v1.cfg', 'export_credentials.cfg', 'debug-credentials.json'))]
        private += [n for n in names if '/playtest/' in n or n.endswith('journal.jsonl')
                    or 'playtest-log-fixture-' in n or 'playtest-native-fixture-' in n
                    or 'HEATSLIDE-playtest-' in n or 'playtest_log' in n]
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
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    report = {'apk': str(apk), 'flavor': flavor, 'bytes': apk.stat().st_size, 'sha256': digest,
              'package': manifest.get('package'), 'version': manifest.get(ANDROID + 'versionName'),
              'version_code': manifest.get(ANDROID + 'versionCode'),
              'minimum_sdk': sdk_info.get(ANDROID + 'minSdkVersion'), 'target_sdk': sdk_info.get(ANDROID + 'targetSdkVersion'),
              'orientation': orientation, 'configuration_changes': changes,
              'permissions': permissions, 'architectures': architectures, 'arm64_page_alignments': alignments,
              'signature_verification': verified.stdout.strip(), 'qa_or_profile_data': private,
              'environments': environments, 'liveries': liveries,
              'debuggable': application.get(ANDROID + 'debuggable') == 'true'}
    (PROJECT / f'qa/{report_name}-build-verification.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    apk.with_suffix('.apk.sha256').write_text(digest + '  ' + apk.name + '\n', encoding='utf-8')
    print(f'{flavor} APK verified: signature, orientation, ARM64 and 16 KB alignment, manifest and private-data exclusions.')


if __name__ == '__main__': main()
