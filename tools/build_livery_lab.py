"""Build one complete, fitted Livery Lab sprite per car and reward slot.

Every variant starts with the stock SVG. Decals fit inside dedicated paint
regions, and the original lights, glass, grilles and tyres are drawn above
those graphics in their stock order. The stock file is never overwritten.
"""

from dataclasses import dataclass
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1] / "assets" / "cars"
NAMES = ("volt", "vanta", "rift", "axis", "wraith", "apex")
NS = "{http://www.w3.org/2000/svg}"
ET.register_namespace("", "http://www.w3.org/2000/svg")

# These factory graphics are replaced by each complete livery.
FACTORY_DECALS = {
    "volt": ("M48 28 H80 L77 63 H51Z", "M52 30 H56 L58 62 H54Z"),
    "vanta": ("M56 20 H61 V76 H54Z M67 20 H72 L74 76 H67Z",
              "M56 152 H61 V177 H55Z M67 152 H72 L73 177 H67Z"),
    "rift": ("M35 34 H47 L93 63 H75Z", "M43 102 H54 L85 122 H72Z"),
    "axis": (),
    "wraith": ("M57 18 H62 V71 H57Z M68 18 H73 V71 H68Z",),
    "apex": ("M57 20 H71 L76 53 L69 82 H59 L52 53Z",),
}


@dataclass(frozen=True)
class Livery:
    paint: str
    stripe: str
    detail: str
    motif: str
    number: str = ""


# Slot order is part of the save format. Each row maps to the same three
# mastery challenges the car already had before Livery Lab.
LIVERIES = {
    "volt": (
        Livery("#344bb4", "#49e8eb", "#a6f9f7", "chevrons"),
        Livery("#f45024", "#fff0c6", "#732521", "sweep", "17"),
        Livery("#e9e6db", "#e84536", "#263548", "rally", "06"),
    ),
    "vanta": (
        Livery("#342851", "#c1b0ff", "#f1e7ff", "twin", "24"),
        Livery("#c82242", "#ffc39b", "#fff1de", "sweep"),
        Livery("#288f79", "#aaf5ca", "#f9f3d9", "offset", "21"),
    ),
    "rift": (
        Livery("#38694e", "#acdf92", "#eae9bd", "chevrons", "08"),
        Livery("#af673b", "#fbe2a3", "#fa9363", "rally", "25"),
        Livery("#285b9c", "#97edff", "#eef7ff", "offset", "16"),
    ),
    "axis": (
        Livery("#99382b", "#ffb262", "#ffdfb7", "sweep", "44"),
        Livery("#24366a", "#87aeff", "#d6e4ff", "twin"),
        Livery("#d99e27", "#ffe084", "#3b3330", "offset", "07"),
    ),
    "wraith": (
        Livery("#236974", "#68e3d5", "#d8faf1", "rally"),
        Livery("#694179", "#f2b8fc", "#ffbba2", "offset", "39"),
        Livery("#9aaebb", "#e9f1f5", "#5a7892", "twin", "12"),
    ),
    "apex": (
        Livery("#542b42", "#ff6779", "#fff0e4", "sweep", "10"),
        Livery("#3e6342", "#c4f367", "#eaffca", "chevrons", "27"),
        Livery("#547689", "#c6ecff", "#eef8f8", "twin", "05"),
    ),
}

# Regions follow the actual car panels in their native 128x200 viewBox.
HOODS = {
    # Volt has a transverse grille between the lamps. Rift has two hood vents.
    "volt": [(43, 46), (85, 46), (86, 65), (42, 65)],
    "vanta": [(46, 34), (82, 34), (82, 69), (46, 69)],
    "rift": [(36, 55), (92, 55), (94, 59.5), (34, 59.5)],
    "wraith": [(46, 33), (82, 33), (85, 67), (43, 67)],
    "apex": [(57, 29), (71, 29), (75, 53), (70, 73), (58, 73), (53, 53)],
}

# Insert hood patterns directly over the painted hood where present.
HOOD_FACE = {
    "volt": "M32 43 L42 31 H86 L96 43 L92 68 H36Z",
    "rift": "M34 33 H94 L97 63 H31Z",
    "wraith": "M50 18 H78 L91 35 L86 73 H42 L37 35Z",
}

# Separate paint areas on the side shoulders. The opposite side is mirrored.
SHOULDERS = {
    "volt": [(26.5, 61), (29.3, 61), (27.6, 113), (24.8, 115)],
    "vanta": [(26, 44), (31, 44), (32, 74), (31, 83), (27, 80)],
    "rift": [(27, 48), (33, 48), (34, 61), (31, 81), (28, 72)],
    "axis": [(29, 44), (42, 44), (40, 68), (36, 80), (29, 75)],
    "wraith": [(28, 65), (34, 65), (38, 78), (35, 91), (31, 89)],
    "apex": [(25.2, 53), (28.2, 54), (31, 67), (28.4, 73)],
}

# Both shoulder shapes are convex with a visible paint gap between them.
SHOULDER_STRIPE = ((0, .09), (1, 0), (1, .38), (.35, .67), (0, .77))
SHOULDER_ACCENT = ((0, .84), (1, .51), (1, .63), (.40, .94), (0, 1))

# Convex shapes on the top of the cabin; none touches the windshield.
ROOFS = {
    "volt": [(46, 100), (82, 100), (84, 117), (44, 117)],
    "vanta": [(49, 103), (79, 103), (82, 123), (46, 123)],
    "rift": [(44, 114), (84, 114), (84, 121), (44, 121)],
    "axis": [(47, 107), (81, 107), (83, 122), (45, 122)],
    "wraith": [(49, 111), (79, 111), (82, 130), (46, 130)],
}

ROOF_FACE = {
    "volt": "M44 98 H84 L87 119 H41Z",
    "vanta": "M47 101 H81 L85 125 H43Z",
    "rift": "M45 101 H83 L86 123 H42Z",
    "axis": "M45 105 H83 L86 124 H42Z",
    "wraith": "M47 109 H81 L85 132 H43Z",
}

# Recolor only paint-related fills and highlights. Colors tied to actual glass,
# lights, tyres and mechanical hardware intentionally keep their values.
SURFACE_COLORS = {
    "volt": {
        "#fbd448": "hood", "#9b781b": "shadow", "#fff2a5": "light",
        "#fdde65": "light", "#ffc72e": "paint", "#f7e6a5": "light",
    },
    "vanta": {
        "#3d355e": "dark", "#62568b": "shadow", "#7562b3": "roof",
        "#d6caff": "light", "#9d88ef": "paint", "#d1bfff": "light", "#c1a8ff": "paint",
    },
    "rift": {
        "#e9eee0": "hood", "#497c70": "shadow", "#e6edda": "roof",
        "#e2ead7": "hood", "#f68e50": "light", "#d5e7ce": "light",
        "#f49c60": "paint", "#d3efcd": "light",
    },
    "axis": {
        "#243139": "roof", "#25373e": "roof", "#ffd3a2": "light",
        "#ffbd7b": "light", "#ffd09b": "paint",
    },
    "wraith": {
        "#253747": "roof", "#aacfe5": "hood", "#d5edfc": "light", "#88bee6": "paint",
        "#e7f5ff": "light", "#bbddf2": "paint",
    },
    "apex": {
        "#ffb297": "light", "#f1c9ad": "light", "#efb99d": "paint",
    },
}

# Normalized motifs are cut to their paint regions. Adjacent color fills are
# laid out with gaps so their edges remain clean at small in-race sizes.
MOTIFS = {
    "chevrons": (
        ((0, .55), (.5, .17), (1, .55), (1, .72), (.5, .38), (0, .72)),
        ((0, .82), (.5, .49), (1, .82), (1, .9), (.5, .61), (0, .9)),
    ),
    "sweep": (
        ((0, .25), (1, .12), (1, .36), (0, .64)),
        ((0, .71), (1, .43), (1, .49), (0, .8)),
    ),
    "rally": (
        ((0, .31), (1, .31), (1, .57), (.27, .57), (0, .76)),
        ((0, .83), (.31, .63), (1, .63), (1, .72), (.33, .72), (0, .96)),
    ),
    "twin": (
        ((.19, 0), (.42, 0), (.42, .84), (.19, 1)),
        ((.54, 0), (.72, 0), (.72, .64), (.54, .76)),
    ),
    "offset": (
        ((0, .22), (.77, .22), (.52, .48), (0, .48)),
        ((.71, .53), (1, .53), (1, .75), (.48, .75)),
    ),
}

# 3x5 vectors stay sharp in SVG and are independent of OS fonts.
NUMERALS = {
    "0": ("111", "101", "101", "101", "111"),
    "1": ("010", "110", "010", "010", "111"),
    "2": ("111", "001", "111", "100", "111"),
    "3": ("111", "001", "111", "001", "111"),
    "4": ("101", "101", "111", "001", "001"),
    "5": ("111", "100", "111", "001", "111"),
    "6": ("111", "100", "111", "101", "111"),
    "7": ("111", "001", "010", "010", "010"),
    "8": ("111", "101", "111", "101", "111"),
    "9": ("111", "101", "111", "001", "111"),
}


def blend(a, b, amount):
    first = bytes.fromhex(a[1:])
    second = bytes.fromhex(b[1:])
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(first, second))


def recolor(body, name, spec):
    paint = spec.paint
    swatches = {
        "paint": paint,
        "hood": blend(paint, "#fff5df", .15),
        "roof": blend(paint, "#172630", .64),
        "shadow": blend(paint, "#13232d", .58),
        "dark": blend(paint, "#14232c", .82),
        "light": blend(paint, "#fff3e0", .51),
    }
    gradients = [e for e in body.iter(NS + "linearGradient") if e.get("id") in {"paint", "p"}]
    assert len(gradients) == 1
    for stop in gradients[0]:
        offset = float(stop.get("offset", 0))
        if offset == 0.0:
            color = blend(paint, "#101c2c", .46)
        elif offset <= .25:
            color = blend(paint, "#fff5e4", .39)
        elif offset >= .98:
            color = blend(paint, "#121d2a", .4)
        else:
            color = blend(paint, "#182638", .12) if offset >= .7 else paint
        stop.set("stop-color", color)
    for element in body.iter():
        for attribute in ("fill", "stroke"):
            tone = SURFACE_COLORS[name].get(element.get(attribute))
            if tone:
                element.set(attribute, swatches[tone])
    for element in list(body):
        if element.get("d") in FACTORY_DECALS[name] or (
            name == "apex" and element.get("d") == "M61 128 H67 V159 H61Z"
        ):
            body.remove(element)


def polygon(parent, points, color):
    if len(points) >= 3 and abs(area(points)) > 0.01:
        data = " ".join(f"{x:.3f},{y:.3f}" for x, y in points)
        ET.SubElement(parent, NS + "polygon", {"points": data, "fill": color})


def area(points):
    pairs = zip(points, points[1:] + points[:1])
    return sum(x * v - y * u for (x, y), (u, v) in pairs) / 2


def cross(a, b, c):
    return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])


def clip(points, bounds):
    """Intersect a decal with a convex stock-panel paint region."""
    edges = bounds if area(bounds) > 0 else bounds[::-1]
    for (x0, y0), (x1, y1) in zip(edges, edges[1:] + edges[:1]):
        if not points:
            break
        start, end = (x0, y0), (x1, y1)
        output = []
        previous = points[-1]
        old = cross(start, end, previous)
        for current in points:
            new = cross(start, end, current)
            if (old >= 0) != (new >= 0):
                amount = old / (old - new)
                output.append(tuple(a + (b - a) * amount for a, b in zip(previous, current)))
            if new >= 0:
                output.append(current)
            previous, old = current, new
        points = output
    return points


def extent(points):
    xs, ys = zip(*points)
    return min(xs), min(ys), max(xs), max(ys)


def applique(parent, region, pattern, color, layout=None):
    x0, y0, x1, y1 = layout or extent(region)
    fitted = [(x0 + (x1 - x0) * x, y0 + (y1 - y0) * y) for x, y in pattern]
    polygon(parent, clip(fitted, region), color)


def insert_group(body, after, name):
    group = ET.Element(NS + "g", {"id": name})
    body.insert(list(body).index(after) + 1, group)
    return group


def by_path(body, path):
    return next(e for e in body if e.get("d") == path)


def number_patch(parent, value, x, y, scale=1.0):
    # One small backing plate under a single race number. The artwork uses
    # integer cutouts like die-cut vinyl instead of relying on a system font.
    badge = ET.SubElement(parent, NS + "g", {"transform": f"translate({x} {y}) scale({scale})"})
    polygon(badge, [(-2, -1), (12, -1), (11, 9), (-3, 9)], "#fff2d8")
    for i, digit in enumerate(value):
        for row, cells in enumerate(NUMERALS[digit]):
            for column, cell in enumerate(cells):
                if cell == "1":
                    ET.SubElement(badge, NS + "rect", {
                        "x": f"{(4 * i + column) * 1.25:.2f}",
                        "y": f"{row * 1.65:.2f}", "width": "1.26",
                        "height": "1.66", "fill": "#162431",
                    })


def add_hood(body, name, spec, base):
    if name not in HOODS:
        return
    hood = HOODS[name]
    face = by_path(body, HOOD_FACE[name]) if name in HOOD_FACE else base
    group = insert_group(body, face, "hood-livery")
    layout = None
    hood_number = spec.number and name != "rift"
    if hood_number:
        # Leave a clear seat in the lower hood for the number plate.
        x0, y0, x1, y1 = extent(hood)
        layout = (x0, y0, x1, y1 - 12)
    for color, pattern in zip((spec.stripe, spec.detail), MOTIFS[spec.motif]):
        applique(group, hood, pattern, color, layout)
    if hood_number:
        number_patch(group, spec.number, 60, extent(hood)[3] - 10)


def add_shoulders(body, name, spec, base):
    group = insert_group(body, base, "shoulder-livery")
    half = SHOULDERS[name]
    for mirrored in (False, True):
        region = [(128 - x, y) for x, y in half] if mirrored else half
        stripe = [(1 - x, y) for x, y in SHOULDER_STRIPE] if mirrored else SHOULDER_STRIPE
        applique(group, region, stripe, spec.stripe)
        if spec.motif in {"twin", "sweep", "chevrons"}:
            accent = [(1 - x, y) for x, y in SHOULDER_ACCENT] if mirrored else SHOULDER_ACCENT
            applique(group, region, accent, spec.detail)


def add_roof(body, name, spec):
    if name not in ROOFS:
        return
    region = ROOFS[name]
    group = insert_group(body, by_path(body, ROOF_FACE[name]), "roof-livery")
    if spec.number and name == "axis":
        number_patch(group, spec.number, 60, 111)
    elif spec.motif in {"offset", "rally", "chevrons"} and name != "volt":
        # Leave the central raised Rift roof vent untouched.
        applique(group, region, ((0, .55), (.29, .05), (.39, .05), (.15, .87)), spec.stripe)
        applique(group, region, ((1, .45), (.71, .95), (.61, .95), (.85, .13)), spec.detail)
        if name == "rift":
            number_patch(group, spec.number, 61, 114.8, .65)


def build():
    destination = ROOT / "lab"
    destination.mkdir(exist_ok=True)
    assert not clip(list(SHOULDER_STRIPE), list(SHOULDER_ACCENT)), "Shoulder decals must stay separated"
    for label, regions in (("hood", HOODS), ("shoulder", SHOULDERS), ("roof", ROOFS)):
        for name, points in regions.items():
            direction = 1 if area(points) > 0 else -1
            assert all(
                direction * cross(points[i - 2], points[i - 1], point) >= 0
                for i, point in enumerate(points)
            ), f"{name} {label} region must be convex"
    for name in NAMES:
        for index, spec in enumerate(LIVERIES[name]):
            stock = ET.parse(ROOT / f"{name}.svg").getroot()
            recolor(stock, name, spec)
            base = next(e for e in stock if e.get("fill") in {"url(#paint)", "url(#p)"})
            add_hood(stock, name, spec, base)
            add_shoulders(stock, name, spec, base)
            add_roof(stock, name, spec)
            ET.indent(stock, space="  ")
            ET.ElementTree(stock).write(destination / f"{name}_{index}.svg", encoding="utf-8")
    print("Built 18 complete Livery Lab sprites.")


if __name__ == "__main__":
    build()
