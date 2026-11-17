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

PROJECT = Path(__file__).resolve().parents[1]
TOOLS = PROJECT.parent / '.android-tools'
GODOT = Path(os.environ.get('HEATSLIDE_GODOT', 'godot'))


def run(command, env):
    result = subprocess.run([str(x) for x in command], cwd=PROJECT, env=env)
    if result.returncode: raise SystemExit(result.returncode)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--flavor', choices=('offline', 'preview', 'google-demo'), default='offline')
    flavor = parser.parse_args().flavor
    preset, apk = {
        'offline': ('Android Test', 'HEATSLIDE-test.apk'),
        'preview': ('Android Commerce Preview', 'HEATSLIDE-commerce-preview.apk'),
        'google-demo': ('Android Google Demo', 'HEATSLIDE-google-demo.apk'),
    }[flavor]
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
    if flavor == 'google-demo':
        environment['GRADLE_USER_HOME'] = str(TOOLS / 'gradle-home')
        run([os.sys.executable, 'tools/prepare_android_demo.py'], environment)
    (PROJECT / 'exports').mkdir(exist_ok=True)
    run([GODOT, '--headless', '--path', '.', '--script', 'tools/build_android_icons.gd', '--log-file', 'qa/android-icons.log'], environment)
    run([GODOT, '--headless', '--editor', '--path', '.', '--import', '--log-file', 'qa/android-import.log', '--quiet'], environment)
    run([GODOT, '--headless', '--path', '.', '--export-debug', preset,
         f'exports/{apk}', '--log-file', f'qa/android-export-{flavor}.log'], environment)
    run([os.sys.executable, PROJECT / 'tools/verify_android.py', '--flavor', flavor], environment)
    print('Ready:', PROJECT / 'exports' / apk)


if __name__ == '__main__': main()
