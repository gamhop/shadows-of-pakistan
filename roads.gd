extends RefCounted

# Mulk ka naqsha: shehar, highways, darya aur nehrein. Sirf data aur hisaab.
# Karachi (0,0) par hai; shumal ka rukh -Z hai. 1 unit = 1 meter.

const LANE := 1.8

# har shehar kitne block (x 65 m): 185 block = 12 km
const CITY_GRID := [185, 185, 185, 185, 185, 185]

# tarteeb cities.gd wali: Karachi, Lahore, Islamabad, Peshawar, Quetta, Multan
const CITY_POS := [
    Vector3(0, 0, 0),
    Vector3(22000, 0, -33000),
    Vector3(9000, 0, -47000),
    Vector3(-12000, 0, -47000),
    Vector3(-19000, 0, -13000),
    Vector3(6000, 0, -21000),
]

# highways: har ek city ki sadak ke sire se shuru aur khatam hoti hai
const HIGHWAYS := [
    [Vector3(32.5, 0, -6020), Vector3(32.5, 0, -6150), Vector3(6032.5, 0, -14850), Vector3(6032.5, 0, -14980)],
    [Vector3(12020, 0, -20967.5), Vector3(12150, 0, -20967.5), Vector3(22032.5, 0, -26850), Vector3(22032.5, 0, -26980)],
    [Vector3(22032.5, 0, -39020), Vector3(22032.5, 0, -39150), Vector3(15150, 0, -46967.5), Vector3(15020, 0, -46967.5)],
    [Vector3(2980, 0, -46967.5), Vector3(2850, 0, -46967.5), Vector3(-5850, 0, -46967.5), Vector3(-5980, 0, -46967.5)],
    [Vector3(-6020, 0, 32.5), Vector3(-6150, 0, 32.5), Vector3(-18967.5, 0, -6850), Vector3(-18967.5, 0, -6980)],
    [Vector3(-12980, 0, -12967.5), Vector3(-12850, 0, -12967.5), Vector3(-150, 0, -20967.5), Vector3(-20, 0, -20967.5)],
]

# pani: pehla Darya-e-Sindh, baqi nehrein aur naale
const WATERS := [
    {"w": 60.0, "pts": [Vector3(-1000, 0, -56000), Vector3(-1000, 0, -40000), Vector3(-4000, 0, -30000), Vector3(-5000, 0, -23000), Vector3(-3000, 0, -14000), Vector3(3000, 0, -10000), Vector3(-8500, 0, -7000), Vector3(-9000, 0, 6600)]},
    {"w": 16.0, "pts": [Vector3(3000, 0, -10000), Vector3(12000, 0, -10500), Vector3(18000, 0, -13000)]},
    {"w": 14.0, "pts": [Vector3(-4000, 0, -30000), Vector3(8000, 0, -34000), Vector3(15000, 0, -33500)]},
    {"w": 10.0, "pts": [Vector3(-1000, 0, -40000), Vector3(12000, 0, -39800), Vector3(29000, 0, -41000)]},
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
