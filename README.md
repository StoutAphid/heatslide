![HEATSLIDE — Keep it sideways. Make them miss.](docs/screenshots/heatslide.png)

<p align="center">
  <strong>6 cars &nbsp; / &nbsp; 7 environments &nbsp; / &nbsp; 2 lives</strong><br>
  <a href="#play-on-desktop">Play on desktop</a> &nbsp; · &nbsp;
  <a href="docs/first-chase.mp4">Watch the first takedown</a> &nbsp; · &nbsp;
  <a href="#under-the-hood">Explore the code</a>
</p>

**HEATSLIDE** is a one-thumb arcade chase built in Godot. A red car is closing in and there's a boulder directly ahead. Hold your line until the interceptor commits, then flick right. You get the coins. It gets the boulder.

<p align="center">
  <img src="docs/screenshots/chase.png" width="31%" alt="Volt drifting between three interceptors and a moored boat at Tidebreak Docks">
  <img src="docs/screenshots/garage.png" width="31%" alt="Garage showing Volt's handling stats and the car selector">
  <img src="docs/screenshots/livery-lab.png" width="31%" alt="Previewing the red Burnline design in Livery Lab">
</p>

## Your first run

- **Steer into a gap.** The car accelerates on its own. Turn sharply to slide, then straighten out for a short burst of speed.
- **Let them commit.** Draw a pursuer toward a solid obstacle and dodge late. A takedown earns 125 base points. Chain close calls and crashes to reach **×5**. Taking damage breaks the chain. Two hits end the run.
- **Grab a pickup.** A shield buys you a hit. Nitro gets you through a gap. A shockwave clears space, spikes punish a tailgater, and magnets and coin caches help fill your wallet.

You start in **Pine Ridge**. Rack up **30 takedowns** across runs to unlock Tidebreak Docks. From there, try Ember Canyon, Suncrest Resort, Blossom Park, Glacier Point and Neon Exchange. Each map streams in as you drive, so you can turn anywhere.

Spend your credits in the garage. Compare Volt, Vanta, Rift, Axis, Wraith and Apex, tune a car with permanent packages, or chase its mastery goals to unlock three fitted liveries. Daily jobs give you another way to earn credits.

## Play on desktop

1. [Download the source ZIP](https://github.com/StoutAphid/heatslide/archive/refs/heads/main.zip) and extract it, or clone this repository.
2. In **Godot 4.7.2** (standard edition), choose **Import** and select [project.godot](project.godot).
3. Let Godot finish importing the artwork and audio, then press **F5** and choose **Start Chase**.

| Action | Desktop | Touch |
| --- | --- | --- |
| Steer | Drag with the left mouse button or use the arrow keys | Drag in the direction you want to go |
| Hold your heading | Release the mouse or keys | Lift your thumb |
| Pause or resume | Space or Esc | Tap pause or resume |

Prefer tapping? Choose **Left / Right** in Settings and hold either half of the screen to turn. There's also a fixed stick. The HUD fits portrait and landscape.

## Under the hood

The two pieces that make a takedown work are the interceptor's commitment to a line and the player's ability to slide out of it. Start with [pursuit.gd](scripts/pursuit.gd) and [vehicle.gd](scripts/vehicle.gd) to see how they interact.

| System | Where to look |
| --- | --- |
| First turn and scoring | [Guided chase](scripts/first_chase.gd) · [Game loop](scripts/game.gd) |
| World generation | [Chunk streaming](scripts/world.gd) · [Map definitions](environments/) · [Procedural scenery](scripts/environment_art.gd) |
| Garage and progression | [Car tuning](cars/) · [Liveries](scripts/liveries.gd) · [Local saves](scripts/progress.gd) · [Jobs](scripts/jobs.gd) |
| Development | [Testing and Android builds](docs/development.md) · [Regression tests](tests/) · [Third-party notices](THIRD_PARTY_NOTICES.md) |

**Project status** · This is a playable snapshot of the 0.34 prototype. The default game runs offline, saves locally and uses the original electronic loop. No account, live ads or purchases are required. The Android build tools are included for developers.
