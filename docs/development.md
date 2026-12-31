# Working on HEATSLIDE

Use the standard Godot 4.7.2 editor. The project uses GDScript and the Compatibility renderer. Import it once before launching from the command line. The examples assume the Godot executable is available as `godot`.

## Desktop checks

```sh
godot --headless --editor --path . --import
godot --headless --path . --script tests/smoke_test.gd
godot --headless --path . --script tests/progression_test.gd
godot --headless --path . --script tests/environments_test.gd
godot --path . --script tests/first_chase_test.gd
godot --path . --script tests/audio_test.gd
```

The last two checks use the desktop window or audio system. Test scenes use isolated progress. A normal game writes to Godot's local user data directory. On Windows, `Play.cmd` accepts a path to the executable via `HEATSLIDE_GODOT` if it isn't on PATH.

## Android

The default Android export is an offline debug build. This snapshot has its own application ID, `com.stoutaphid.heatslide`, so it installs separately from the original playtest.

The optional Windows helpers require Python 3.11 and Godot 4.7.2. Open the editor once first. Set `HEATSLIDE_GODOT` to the full path of the console executable. The setup helper downloads the JDK, Android SDK and matching templates into a sibling folder named `.android-tools`. Review the SDK terms when prompted. The build helper backs up and changes Godot's Android editor settings and creates local debug signing credentials. Use a dedicated workspace and keep those files private.

```powershell
python tools/setup_android.py
python tools/build_android.py
```

The output is `exports/HEATSLIDE-test.apk`. Check it on your device before relying on touch controls, rotation or performance.

Optional preview and playtest code is retained for reference. Those flavors depend on additional Gradle setup. The Firebase variant requires a separate client configuration for this package and a matching `HEATSLIDE_FIREBASE_PROJECT` environment variable. No private configuration, signing keys, test results or account details ship here. The default desktop game and offline export don't need those services.
