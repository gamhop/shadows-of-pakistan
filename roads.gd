extends RefCounted

# Mulk ka naqsha: shehar, highways, darya aur nehrein. Sirf data aur hisaab.
# Karachi (0,0) par hai; shumal ka rukh -Z hai. 1 unit = 1 meter.

const LANE := 1.8

# har shehar kitne block (x 65 m): Karachi 4 km, baqi 3 km
const CITY_GRID := [61, 47, 47, 47, 47, 47]

# tarteeb cities.gd wali: Karachi, Lahore, Islamabad, Peshawar, Quetta, Multan
const CITY_POS := [
    Vector3(0, 0, 0),
    Vector3(8500, 0, -16000),
    Vector3(3500, 0, -23000),
    Vector3(-5000, 0, -23000),
    Vector3(-7500, 0, -7500),
    Vector3(2500, 0, -10000),
]

# highways: har ek city ki sadak ke sire se shuru aur khatam hoti hai
const HIGHWAYS := [
    [Vector3(32.5, 0, -1990), Vector3(32.5, 0, -2150), Vector3(2532.5, 0, -8300), Vector3(2532.5, 0, -8465)],
    [Vector3(4035, 0, -9967.5), Vector3(4200, 0, -9967.5), Vector3(8532.5, 0, -14300), Vector3(8532.5, 0, -14465)],
    [Vector3(8532.5, 0, -17535), Vector3(8532.5, 0, -17700), Vector3(5200, 0, -22967.5), Vector3(5035, 0, -22967.5)],
    [Vector3(1965, 0, -22967.5), Vector3(1800, 0, -22967.5), Vector3(-3300, 0, -22967.5), Vector3(-3465, 0, -22967.5)],
    [Vector3(-1990, 0, 32.5), Vector3(-2150, 0, 32.5), Vector3(-7467.5, 0, -5800), Vector3(-7467.5, 0, -5965)],
    [Vector3(-5965, 0, -7467.5), Vector3(-5800, 0, -7467.5), Vector3(800, 0, -9967.5), Vector3(965, 0, -9967.5)],
]

# pani: pehla Darya-e-Sindh, baqi nehrein aur naale
const WATERS := [
    {"w": 60.0, "pts": [Vector3(500, 0, -25500), Vector3(500, 0, -21000), Vector3(1500, 0, -18000), Vector3(-200, 0, -13000), Vector3(-200, 0, -8000), Vector3(2000, 0, -4500), Vector3(-2800, 0, -2500), Vector3(-3000, 0, 2400)]},
    {"w": 16.0, "pts": [Vector3(5000, 0, -5500), Vector3(-200, 0, -8000), Vector3(-3500, 0, -8200)]},
    {"w": 14.0, "pts": [Vector3(-200, 0, -13000), Vector3(3500, 0, -13800), Vector3(6800, 0, -13000)]},
    {"w": 10.0, "pts": [Vector3(1500, 0, -18000), Vector3(6000, 0, -19500), Vector3(10500, 0, -19000)]},
]


static func half(i: int) -> float:
    return CITY_GRID[i] * 65.0 / 2.0 + 7.5


static func length(i: int) -> float:
    var total := 0.0
    var pts: Array = HIGHWAYS[i]
    for k in range(pts.size() - 1):
        var a: Vector3 = pts[k]
        var b: Vector3 = pts[k + 1]
        total += a.distance_to(b)
    return total


# highway par s meter door: [jagah, rukh]
static func at(i: int, s: float) -> Array:
    var pts: Array = HIGHWAYS[i]
    var left := maxf(s, 0.0)
    for k in range(pts.size() - 1):
        var a: Vector3 = pts[k]
        var b: Vector3 = pts[k + 1]
        var seg := a.distance_to(b)
        if left <= seg or k == pts.size() - 2:
            var dir := (b - a) / seg
            return [a + dir * minf(left, seg), dir]
        left -= seg
    return [Vector3.ZERO, Vector3.FORWARD]


# gaari ki jagah se highway par us ka s (pichle s ke aas paas)
static func project(i: int, pos: Vector3, s: float) -> float:
    var pts: Array = HIGHWAYS[i]
    var start := 0.0
    var best := s
    var best_d := INF
    for k in range(pts.size() - 1):
        var a: Vector3 = pts[k]
        var b: Vector3 = pts[k + 1]
        var seg := a.distance_to(b)
        if s >= start - 20.0 and s <= start + seg + 20.0:
            var dir := (b - a) / seg
            var t := clampf((pos - a).dot(dir), 0.0, seg)
            var d := Vector2(pos.x - a.x - dir.x * t, pos.z - a.z - dir.z * t).length()
            if d < best_d:
                best_d = d
                best = start + t
        start += seg
    return best
