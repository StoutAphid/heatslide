"""Prepare the generated Godot Gradle template for Google's private demo ads."""
from pathlib import Path
import json
import os
import zipfile
from xml.etree import ElementTree as ET

from setup_android import ROOT, VERSION, RemoteZip, request, unpack

PROJECT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / 'templates' / VERSION / 'android_source.zip'
BUILD = PROJECT / 'android' / 'build'
OVERLAY = Path(__file__).with_name('android_demo')
DEPENDENCY = "    debugImplementation 'com.google.android.gms:play-services-ads:25.5.0'\n"
FIREBASE = """    debugImplementation platform('com.google.firebase:firebase-bom:35.3.0')
    debugImplementation 'com.google.firebase:firebase-analytics'
"""
CONFIG = BUILD / 'src/standardDebug/google-services.json'
ANALYTICS_JAVA = BUILD / 'src/standardDebug/java/com/godot/game/HeatslideAnalytics.java'
PRIVACY_FLAGS = (
    'firebase_analytics_collection_enabled',
    'google_analytics_adid_collection_enabled',
    'google_analytics_default_allow_analytics_storage',
    'google_analytics_default_allow_ad_storage',
    'google_analytics_default_allow_ad_user_data',
    'google_analytics_default_allow_ad_personalization_signals',
    'google_analytics_automatic_screen_reporting_enabled',
)


def checked_config(path):
    if not path.is_file():
        raise SystemExit('Download google-services.json for com.stoutaphid.heatslide to Downloads first. See docs/development.md.')
    try:
        data = json.loads(path.read_text(encoding='utf-8-sig'))
        if 'private_key' in data or data.get('type') == 'service_account':
            raise ValueError
        info = data['project_info']
        client = next(c for c in data['client'] if
                      c['client_info']['android_client_info']['package_name'] == 'com.stoutaphid.heatslide')
        app_id = client['client_info']['mobilesdk_app_id']
        if not (info['project_id'] and app_id.startswith(f"1:{info['project_number']}:android:")
                and client['api_key'][0]['current_key']):
            raise ValueError
    except (AttributeError, IndexError, KeyError, StopIteration, TypeError, ValueError):
        raise SystemExit('Expected an Android Firebase client config for com.stoutaphid.heatslide. Never use a service account key.') from None
    return data


def analytics_manifest():
    android = 'http://schemas.android.com/apk/res/android'
    ET.register_namespace('android', android)
    ET.register_namespace('tools', 'http://schemas.android.com/tools')
    doc = ET.parse(OVERLAY / 'AndroidManifest.xml')
    # This APK never uses Play install attribution.
    doc.getroot().insert(0, ET.Element('uses-permission', {
        f'{{{android}}}name': 'com.google.android.finsky.permission.BIND_GET_INSTALL_REFERRER_SERVICE',
        '{http://schemas.android.com/tools}node': 'remove',
    }))
    app = doc.getroot().find('application')
    entries = {name: 'false' for name in PRIVACY_FLAGS}
    entries['org.godotengine.plugin.v2.HeatslideAnalytics'] = 'com.godot.game.HeatslideAnalytics'
    for name, value in entries.items():
        ET.SubElement(app, 'meta-data', {f'{{{android}}}name': name, f'{{{android}}}value': value})
    return ET.tostring(doc.getroot(), encoding='utf-8', xml_declaration=True)


def get_template():
    if TEMPLATE.exists():
        return
    with request('https://api.github.com/repos/godotengine/godot-builds/releases/tags/' + VERSION) as response:
        release = json.load(response)
    asset = next(item for item in release['assets'] if item['name'] == f'Godot_v{VERSION}_export_templates.tpz')
    with zipfile.ZipFile(RemoteZip(asset['browser_download_url'], asset['size'])) as archive:
        entry = next(name for name in archive.namelist() if name.endswith('/android_source.zip'))
        content = archive.read(entry)
    temporary = TEMPLATE.with_suffix('.zip.part')
    temporary.write_bytes(content)
    temporary.replace(TEMPLATE)


def main():
    source = os.environ.get('HEATSLIDE_PLAYTEST_CONFIG')
    playtest = checked_config(Path(source)) if source else None
    if playtest and CONFIG.exists():
        raise SystemExit('A Firebase config already exists in the generated template. Move it out before building.')
    get_template()
    if not (BUILD / 'gradlew.bat').exists():
        unpack(TEMPLATE, BUILD)
    BUILD.parent.joinpath('.build_version').write_text(VERSION.replace('-', '.', 1), encoding='utf-8')
    BUILD.joinpath('.gdignore').touch()
    with zipfile.ZipFile(TEMPLATE) as archive:
        gradle = archive.read('build.gradle').decode('utf-8')
        config = archive.read('config.gradle').decode('utf-8')
        properties = archive.read('gradle.properties').decode('utf-8')
    if playtest:
        gradle = gradle.replace('plugins {\n', "plugins {\n    id 'com.google.gms.google-services' version '4.6.0'\n", 1)
    deps = DEPENDENCY + (FIREBASE if playtest else '')
    gradle = gradle.replace('dependencies {\n', 'dependencies {\n' + deps, 1)
    if DEPENDENCY not in gradle:
        raise SystemExit('Unexpected Godot Android dependency block')
    config = config.replace("androidGradlePlugin: '8.6.1'", "androidGradlePlugin: '8.10.1'")
    config = config.replace("buildTools         : '36.1.0'", "buildTools         : '36.0.0'")
    BUILD.joinpath('build.gradle').write_text(gradle, encoding='utf-8')
    BUILD.joinpath('config.gradle').write_text(config, encoding='utf-8')
    # A persistent Windows daemon retains the console export's inherited pipes.
    BUILD.joinpath('gradle.properties').write_text(properties.rstrip() + '\norg.gradle.daemon=false\n', encoding='utf-8')
    folder = BUILD / 'src/debug/java/com/godot/game'
    folder.mkdir(parents=True, exist_ok=True)
    folder.joinpath('HeatslideDemoAds.java').write_bytes(OVERLAY.joinpath('HeatslideDemoAds.java').read_bytes())
    # Godot regenerates src/debug/AndroidManifest.xml to apply export options.
    manifest = BUILD / 'src/standardDebug/AndroidManifest.xml'
    manifest.parent.mkdir(parents=True, exist_ok=True)
    if playtest:
        manifest.write_bytes(analytics_manifest())
        ANALYTICS_JAVA.parent.mkdir(parents=True, exist_ok=True)
        ANALYTICS_JAVA.write_bytes(OVERLAY.joinpath(ANALYTICS_JAVA.name).read_bytes())
        CONFIG.write_text(json.dumps(playtest), encoding='utf-8')
    else:
        manifest.write_bytes(OVERLAY.joinpath('AndroidManifest.xml').read_bytes())
        ANALYTICS_JAVA.unlink(missing_ok=True)
    print('Godot Android demo template ready:', BUILD)


if __name__ == '__main__':
    main()
