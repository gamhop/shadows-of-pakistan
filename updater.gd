extends CanvasLayer

# App ke andar update: public releases repo mein nayi build ho to UPDATE button dikhta hai.
# Koi token nahi chahiye (repo public hai). Yahan token KABHI na daalein.

const BuildInfo := preload("res://build_info.gd")
const API := "https://api.github.com/repos/gamhop/shadows-of-pakistan-release/releases/latest"

var btn: Button
var apk_url := ""


func _ready() -> void:
    layer = 9
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    btn = Button.new()
    btn.visible = false
    btn.focus_mode = Control.FOCUS_NONE
    btn.add_theme_font_size_override("font_size", 36)
    root.add_child(btn)
    btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    btn.offset_left = -340.0
    btn.offset_right = -40.0
    btn.offset_top = 360.0
    btn.offset_bottom = 450.0
    btn.pressed.connect(_on_pressed)

    if BuildInfo.BUILD == "dev":
        return
    var http := HTTPRequest.new()
    http.timeout = 15.0
    add_child(http)
    http.request_completed.connect(_on_done)
    http.request(API, ["User-Agent: shadows-of-pakistan", "Accept: application/vnd.github+json"])


func _on_done(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        return    # internet nahi ya release nahi: chup chaap game chalta rahe
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not (data is Dictionary):
        return
    var latest := int(str(data.get("tag_name", "")).trim_prefix("build-"))
    var mine := int(str(BuildInfo.BUILD).get_slice("-", 0))
    if latest <= mine:
        return
    for a in data.get("assets", []):
        if str(a.get("name", "")).ends_with(".apk"):
            apk_url = str(a.get("browser_download_url", ""))
    if apk_url != "":
        btn.text = "UPDATE (%d)" % latest
        btn.visible = true


func _on_pressed() -> void:
    OS.shell_open(apk_url)    # browser APK download karega
