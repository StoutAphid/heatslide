# Third-party notices

## Barlow typeface

Copyright 2017 The Barlow Project Authors (https://github.com/jpt/barlow).
Barlow Medium, Bold and ExtraBold are distributed under the SIL Open Font
License 1.1. The unmodified font files and full licence are in assets/fonts/.
Source: https://github.com/google/fonts/tree/main/ofl/barlow.
Keep assets/fonts/OFL.txt with distributed copies of these font files,
including native and Android exports.

## Original game assets

HEATSLIDE car/world artwork and the synthesis-based sound effects rendered by
tools/build_audio.py are original project assets. Their source recipes are
included for future editing and regeneration.

## Soundtrack

The public edition uses the project's original electronic loop, generated
by tools/build_audio.py. The separate track used in the private playtest
and its source recordings are excluded.

## Launcher illustration

The replacement HEATSLIDE launcher car illustration was created for this
project using the built-in image generation tool. It uses no downloaded
car-brand artwork. The original foreground is retained
in assets/branding/ for development; Android ships the baked launcher assets.

## Google Mobile Ads SDK

The private Google Demo and Playtest builds use Google's Mobile Ads SDK 25.5.0 and
the public sample app and rewarded unit IDs. The offline and commerce-preview
APKs do not include the SDK. See [Google's sample ad documentation](https://developers.google.com/admob/android/test-ads)
for details.

## Google Analytics for Firebase

The private Android Playtest build alone adds Firebase Analytics through
Firebase Android BoM 35.3.0 and the Google services Gradle plugin 4.6.0.
See [Firebase Android setup](https://firebase.google.com/docs/android/setup)
and [Analytics collection settings](https://firebase.google.com/docs/analytics/android/configure-data-collection).

The silent reminder icon is an original vector. The Android scheduler uses
platform APIs without an external messaging SDK.
