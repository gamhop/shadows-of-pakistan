extends RefCounted

# Mulk ka naqsha: shehar, highways, darya aur nehrein. Sirf data aur hisaab.
# Karachi (0,0) par hai; shumal ka rukh -Z hai. 1 unit = 1 meter.

const LANE := 1.8

# tarteeb cities.gd wali: Karachi, Lahore, Islamabad, Peshawar, Quetta, Multan
const CITY_POS := [
    Vector3(0, 0, 0),
    Vector3(5700, 0, -15000),
    Vector3(3300, 0, -20250),
    Vector3(-600, 0, -21300),
    Vector3(-4800, 0, -9000),
    Vector3(2700, 0, -10500),
]

# highways: har ek city ki sadak ke sire se shuru aur khatam hoti hai
const HIGHWAYS := [
    [Vector3(32.5, 0, -170), Vector3(32.5, 0, -300), Vector3(2732.5, 0, -10200), Vector3(2732.5, 0, -10330)],
    [Vector3(2732.5, 0, -10670), Vector3(2732.5, 0, -10800), Vector3(5732.5, 0, -14700), Vector3(5732.5, 0, -14830)],
    [Vector3(5732.5, 0, -15170), Vector3(5732.5, 0, -15300), Vector3(3332.5, 0, -19950), Vector3(3332.5, 0, -20080)],
    [Vector3(3130, 0, -20217.5), Vector3(3000, 0, -20217.5), Vector3(-300, 0, -21267.5), Vector3(-430, 0, -21267.5)],
    [Vector3(-170, 0, 32.5), Vector3(-300, 0, 32.5), Vector3(-4767.5, 0, -8700), Vector3(-4767.5, 0, -8830)],
    [Vector3(-4630, 0, -8967.5), Vector3(-4500, 0, -8967.5), Vector3(2400, 0, -10467.5), Vector3(2530, 0, -10467.5)],
]

# pani: pehla Darya-e-Sindh, baqi nehrein aur naale
const WATERS := [
    {"w": 60.0, "pts": [Vector3(-300, 0, -23200), Vector3(500, 0, -18500), Vector3(1500, 0, -14000), Vector3(1900, 0, -10800), Vector3(2600, 0, -6500), Vector3(-400, 0, -3000), Vector3(-1800, 0, 500)]},
    {"w": 16.0, "pts": [Vector3(2600, 0, -6500), Vector3(500, 0, -7800), Vector3(-2000, 0, -7600)]},
    {"w": 14.0, "pts": [Vector3(1850, 0, -11400), Vector3(3600, 0, -11900), Vector3(4800, 0, -12900)]},
    {"w": 10.0, "pts": [Vector3(1500, 0, -14000), Vector3(4200, 0, -13300), Vector3(6800, 0, -13700)]},
]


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
