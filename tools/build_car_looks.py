"""Build complete native SVG looks so factory graphics never double up.

Run from any directory after editing the paint/livery/trim authoring sources.
Godot imports the resulting SVGs normally; no Python is needed to play.
"""
from copy import deepcopy
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1] / "assets" / "cars"
NAMES = ("volt", "vanta", "rift", "axis", "wraith", "apex")
NS = "{http://www.w3.org/2000/svg}"
ET.register_namespace("", "http://www.w3.org/2000/svg")

# Replacement liveries replace these painted factory graphics. Glass, lights,
# tyres, vents, shading and the silhouette always come from the original body.
FACTORY_DECALS = {
    "volt": ("M48 28 H80 L77 63 H51Z", "M52 30 H56 L58 62 H54Z"),
    "vanta": ("M56 20 H61 V76 H54Z M67 20 H72 L74 76 H67Z",
              "M56 152 H61 V177 H55Z M67 152 H72 L73 177 H67Z"),
    "rift": ("M35 34 H47 L93 63 H75Z", "M43 102 H54 L85 122 H72Z"),
    "axis": (),
    "wraith": ("M57 18 H62 V71 H57Z M68 18 H73 V71 H68Z",),
    "apex": ("M57 20 H71 L76 53 L69 82 H59 L52 53Z",),
}


def build():
    output = ROOT / "finished"
    output.mkdir(exist_ok=True)
    count = 0
    for name in NAMES:
        for bits in range(1, 8):
            body = ET.parse(ROOT / "paint" / f"{name}_alt.svg" if bits & 1
                            else ROOT / f"{name}.svg").getroot()
            if bits & 2:
                for item in list(body):
                    if item.tag == NS + "path" and item.get("d") in FACTORY_DECALS[name]:
                        body.remove(item)
            # The source decals occupy separate body panels. Carbon panels do
            # not receive livery stripes, and the spoiler does not receive side art.
            for flag, folder in ((4, "trim"), (2, "livery")):
                if bits & flag:
                    layer = ET.parse(ROOT / folder / f"{name}.svg").getroot()
                    for item in layer:
                        body.append(deepcopy(item))
            ET.ElementTree(body).write(output / f"{name}_{bits}.svg", encoding="unicode")
            count += 1
    print(f"Built {count} complete car looks; stock bodies stay unchanged.")


if __name__ == "__main__":
    build()
