"""Build the private signed test APK using the portable dependencies.

Uses a local standard Android debug key, never a production signing identity.
Only the Android tool paths in Godot's editor preferences are configured;
other preferences are retained and the pre-change file is backed up locally.
"""
from pathlib import Path
import argparse
import json
import os
import re
import secrets
import subprocess
import tempfile

PROJECT = Path(__file__).resolve().parents[1]
TOOLS = PROJECT.parent / '.android-tools'
GODOT = Path(os.environ.get('HEATSLIDE_GODOT', 'godot'))


def run(command, env):
    result = subprocess.run([str(x) for x in command], cwd=PROJECT, env=env)
    if result.returncode: raise SystemExit(result.returncode)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--flavor', choices=('offline', 'preview', 'google-demo', 'playtest'), default='offline')
    parser.add_argument('--firebase-config', type=Path, help='Android client google-services.json for the playtest only')
    parser.add_argument('--check-only', action='store_true', help='Build and verify a disposable playtest APK with inert fixture data')
    args = parser.parse_args()
    if args.check_only and (args.flavor != 'playtest' or args.firebase_config):
        parser.error('--check-only is for the playtest without a real Firebase config')
    if args.firebase_config and args.flavor != 'playtest':
        parser.error('Firebase is exclusive to the private playtest')
    if args.check_only:
        with tempfile.TemporaryDirectory(dir=PROJECT / 'qa') as scratch:
            fixture = Path(scratch) / 'google-services.json'
            fixture.write_text(json.dumps({
                'project_info': {'project_number': '000000000000', 'project_id': 'heatslide-build-check'},
                'client': [{'client_info': {'mobilesdk_app_id': '1:000000000000:android:0000000000000000',
                                            'android_client_info': {'package_name': 'com.stoutaphid.heatslide'}},
                            'api_key': [{'current_key': 'build-check-only'}]}],
                'configuration_version': '1',
            }), encoding='utf-8')
            build(args.flavor, fixture, Path(scratch))
        print('Check only. No installable playtest was exported to the exports folder.')
    else:
        build(args.flavor, args.firebase_config, PROJECT / 'exports')


def build(flavor, firebase_config, output):
    preset, apk = {
        'offline': ('Android Test', 'HEATSLIDE-test.apk'),
        'preview': ('Android Commerce Preview', 'HEATSLIDE-commerce-preview.apk'),
        'google-demo': ('Android Google Demo', 'HEATSLIDE-google-demo.apk'),
        'playtest': ('Android Private Playtest', 'HEATSLIDE-playtest.apk'),
    }[flavor]
    if flavor == 'playtest':
        from prepare_android_demo import CONFIG, checked_config
        firebase_config = firebase_config or PROJECT / 'backups/google-services.json'
        checked_config(firebase_config, fixture=(output != PROJECT / 'exports'))
        if CONFIG.exists():
            raise SystemExit('An existing google-services.json is in the generated template. Move it out before building.')
    ready = TOOLS / 'ready.json'
    if not ready.exists(): raise SystemExit('Run python tools/setup_android.py first.')
    config = json.loads(ready.read_text(encoding='utf-8'))
    java, sdk = Path(config['java']), Path(config['sdk'])
    environment = dict(os.environ, JAVA_HOME=str(java), ANDROID_HOME=str(sdk), ANDROID_SDK_ROOT=str(sdk))
    environment['PATH'] = str(java / 'bin') + os.pathsep + environment['PATH']
    key = TOOLS / 'debug.keystore'
    credentials_path = TOOLS / 'debug-credentials.json'
    if credentials_path.exists():
        credentials = json.loads(credentials_path.read_text(encoding='utf-8'))
    else:
        if key.exists(): raise SystemExit('Restore the local debug-credentials.json for the existing signing key.')
        credentials = {'alias': 'heatslide-debug', 'password': secrets.token_urlsafe(32)}
        credentials_path.write_text(json.dumps(credentials), encoding='utf-8')
    environment['HEATSLIDE_DEBUG_KEYPASS'] = credentials['password']
    if not key.exists():
        run([java / 'bin/keytool.exe', '-genkeypair', '-keystore', key, '-alias', credentials['alias'],
             '-storepass:env', 'HEATSLIDE_DEBUG_KEYPASS', '-keypass:env', 'HEATSLIDE_DEBUG_KEYPASS',
             '-dname', 'CN=HEATSLIDE Local Test,O=HEATSLIDE,C=US',
             '-keyalg', 'RSA', '-keysize', '2048', '-validity', '10000', '-noprompt'], environment)
    preferences = Path(os.environ['APPDATA']) / 'Godot/editor_settings-4.7.tres'
    if not preferences.exists(): raise SystemExit('Open Godot once to create its editor preferences, then rerun.')
    original = preferences.read_text(encoding='utf-8')
    settings = original
    values = {'export/android/java_sdk_path': java, 'export/android/android_sdk_path': sdk,
              'export/android/debug_keystore': key,
              'export/android/debug_keystore_user': credentials['alias'],
              'export/android/debug_keystore_pass': credentials['password']}
    for name, path in values.items():
        line = name + '=' + json.dumps(path.as_posix() if isinstance(path, Path) else path)
        if re.search(r'^' + re.escape(name) + r'=', settings, flags=re.M):
            settings = re.sub(r'^' + re.escape(name) + r'=.*$', lambda _: line, settings, flags=re.M)
        else:
            settings = settings.rstrip() + '\n' + line + '\n'
    if settings != original:
        backup = TOOLS / 'editor-settings-before-android.tres'
        if not backup.exists(): backup.write_text(original, encoding='utf-8')
        preferences.write_text(settings, encoding='utf-8')
    environment.pop('HEATSLIDE_PLAYTEST_CONFIG', None)
    environment.pop('HEATSLIDE_CONFIG_FIXTURE', None)
    if flavor in ('google-demo', 'playtest'):
        environment['GRADLE_USER_HOME'] = str(TOOLS / 'gradle-home')
    output.mkdir(exist_ok=True)
    run([GODOT, '--headless', '--path', '.', '--script', 'tools/build_android_icons.gd', '--log-file', 'qa/android-icons.log'], environment)
    run([GODOT, '--headless', '--editor', '--path', '.', '--import', '--log-file', 'qa/android-import.log', '--quiet'], environment)
    prepare = [os.sys.executable, 'tools/prepare_android_demo.py']
    # Use only the verified, already cached Gradle dependencies for this private trial.
    gradle_settings = PROJECT / 'android/build/settings.gradle'
    before = None
    try:
        if flavor == 'playtest':
            environment['HEATSLIDE_PLAYTEST_CONFIG'] = str(firebase_config.resolve())
            if output != PROJECT / 'exports': environment['HEATSLIDE_CONFIG_FIXTURE'] = '1'
        if flavor in ('google-demo', 'playtest'):
            run(prepare, environment)
        if flavor == 'playtest':
            before = gradle_settings.read_bytes()
            gradle_settings.write_bytes(before + b'\ngradle.startParameter.offline = true\n')
        run([GODOT, '--headless', '--path', '.', '--export-debug', preset,
             (output / apk).as_posix(), '--log-file', f'qa/android-export-{flavor}.log'], environment)
        run([os.sys.executable, PROJECT / 'tools/verify_android.py', '--flavor', flavor, '--folder', output], environment)
    finally:
        if flavor == 'playtest':
            if before is not None: gradle_settings.write_bytes(before)
            environment.pop('HEATSLIDE_PLAYTEST_CONFIG', None)
            CONFIG.unlink(missing_ok=True)
            run(prepare, environment)
    if output == PROJECT / 'exports':
        print('Ready:', output / apk)


if __name__ == '__main__': main()
