extends RefCounted

# Mulk ka naqsha: shehar, highways, darya aur nehrein. Sirf data aur hisaab.
# Karachi (0,0) par hai; shumal ka rukh -Z hai. 1 unit = 1 meter.

const LANE := 1.8

# har shehar kitne block (x 65 m): 185 block = 12 km
const CITY_GRID := [185, 185, 185, 185, 185, 185]

# tarteeb cities.gd wali: Karachi, Lahore, Islamabad, Peshawar, Quetta, Multan
const CITY_POS := [
    Vector3(0, 0, 0),
    Vector3(13240, 0, -13240),
    Vector3(13240, 0, -26480),
    Vector3(0, 0, -26480),
    Vector3(-13240, 0, 0),
    Vector3(0, 0, -13240),
]

# highways: har ek city ki sadak ke sire se shuru aur khatam hoti hai
const HIGHWAYS := [
    [Vector3(32.5, 0, -6020), Vector3(32.5, 0, -6150), Vector3(32.5, 0, -7090), Vector3(32.5, 0, -7220)],
    [Vector3(6020, 0, -13207.5), Vector3(6150, 0, -13207.5), Vector3(7090, 0, -13207.5), Vector3(7220, 0, -13207.5)],
    [Vector3(13272.5, 0, -19260), Vector3(13272.5, 0, -19390), Vector3(13272.5, 0, -20330), Vector3(13272.5, 0, -20460)],
    [Vector3(7220, 0, -26447.5), Vector3(7090, 0, -26447.5), Vector3(6150, 0, -26447.5), Vector3(6020, 0, -26447.5)],
    [Vector3(-6020, 0, 32.5), Vector3(-6150, 0, 32.5), Vector3(-7090, 0, 32.5), Vector3(-7220, 0, 32.5)],
    [Vector3(-7292.5, 0, -6020), Vector3(-7292.5, 0, -6150), Vector3(-6150, 0, -7292.5), Vector3(-6020, 0, -7292.5)],
]

# pani: shehron ke beech ki khali jagah mein; jahan sadak guzre wahan pul
const WATERS := [
    {"w": 60.0, "pts": [Vector3(-6620, 0, -56000), Vector3(-6620, 0, 6600)]},
    {"w": 16.0, "pts": [Vector3(-6620, 0, -6620), Vector3(18000, 0, -6620)]},
    {"w": 14.0, "pts": [Vector3(-6620, 0, -19860), Vector3(20000, 0, -19860)]},
    {"w": 10.0, "pts": [Vector3(6620, 0, -6620), Vector3(6620, 0, -33000)]},
]


# bohat door jane par game dunya ko khiska kar khilari ke qareeb rakhti hai (warna sab kaanpta hai)
# asal naqshe ki jagah = screen wali jagah + offset
static func offset() -> Vector3:
    return Engine.get_meta("world_offset", Vector3.ZERO)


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
