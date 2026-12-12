"""Prepare the generated Godot Gradle template for Google's private demo ads."""
from pathlib import Path
import json
import zipfile

from setup_android import ROOT, VERSION, RemoteZip, request, unpack

PROJECT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / 'templates' / VERSION / 'android_source.zip'
BUILD = PROJECT / 'android' / 'build'
OVERLAY = Path(__file__).with_name('android_demo')
DEPENDENCY = "    debugImplementation 'com.google.android.gms:play-services-ads:25.5.0'\n"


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
    get_template()
    if not (BUILD / 'gradlew.bat').exists():
        unpack(TEMPLATE, BUILD)
    BUILD.parent.joinpath('.build_version').write_text(VERSION.replace('-', '.', 1), encoding='utf-8')
    BUILD.joinpath('.gdignore').touch()
    with zipfile.ZipFile(TEMPLATE) as archive:
        gradle = archive.read('build.gradle').decode('utf-8')
        config = archive.read('config.gradle').decode('utf-8')
        properties = archive.read('gradle.properties').decode('utf-8')
    gradle = gradle.replace('dependencies {\n', 'dependencies {\n' + DEPENDENCY, 1)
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
    manifest.write_bytes(OVERLAY.joinpath('AndroidManifest.xml').read_bytes())
    print('Godot Android demo template ready:', BUILD)


if __name__ == '__main__':
    main()
