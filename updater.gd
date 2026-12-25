extends CanvasLayer

# App ke andar update: nayi build ho to UPDATE button, dabane par usi button mein
# download ki progress, phir INSTALL. Browser nahi khulta.
# Koi token nahi chahiye (releases repo public hai). Yahan token KABHI na daalein.

const BuildInfo := preload("res://build_info.gd")
const API := "https://api.github.com/repos/gamhop/shadows-of-pakistan-release/releases/latest"

enum { IDLE, DOWNLOADING, READY }

var btn: Button
var fill: ColorRect
var apk_url := ""
var apk_size := 0
var latest := 0
var state := IDLE
var down: HTTPRequest
var path := ""


func _ready() -> void:
    layer = 9
    process_mode = Node.PROCESS_MODE_ALWAYS
    var root := Control.new()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(root)
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    btn = Button.new()
    btn.visible = false
    btn.focus_mode = Control.FOCUS_NONE
    btn.clip_text = true
    btn.add_theme_font_size_override("font_size", 32)
    root.add_child(btn)
    btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    btn.offset_left = -760.0
    btn.offset_right = -320.0
    btn.offset_top = 30.0
    btn.offset_bottom = 120.0
    btn.pressed.connect(_on_pressed)
    fill = ColorRect.new()                       # progress ki hari patti
    fill.color = Color(0.2, 0.85, 0.35, 0.35)
    fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fill.size = Vector2(0, 100)
    btn.add_child(fill)

    if BuildInfo.BUILD == "dev":
        return
    var http := HTTPRequest.new()
    http.timeout = 15.0
    add_child(http)
    http.request_completed.connect(_on_checked)
    http.request(API, ["User-Agent: shadows-of-pakistan", "Accept: application/vnd.github+json"])


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        return    # internet nahi ya release nahi: chup chaap game chalta rahe
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not (data is Dictionary):
        return
    latest = int(str(data.get("tag_name", "")).trim_prefix("build-"))
    var mine := int(str(BuildInfo.BUILD).get_slice("-", 0))
    if latest <= mine:
        return
    for a in data.get("assets", []):
        if str(a.get("name", "")).ends_with(".apk"):
            apk_url = str(a.get("browser_download_url", ""))
            apk_size = int(a.get("size", 0))
    if apk_url == "":
        return
    path = _folder().path_join("update-%d.apk" % latest)
    if apk_size > 0 and _file_size(path) == apk_size:
        _ready_to_install()      # pehle hi download ho chuki
    else:
        btn.text = "UPDATE (%d)  %.0f MB" % [latest, apk_size / 1048576.0]
    btn.visible = true


# installer sirf app ke "external files" folder se file parh sakta hai
func _folder() -> String:
    if Engine.has_singleton("AndroidRuntime"):
        var activity = Engine.get_singleton("AndroidRuntime").getActivity()
        var dir = activity.getExternalFilesDir(null)
        if dir != null:
            return str(dir.getAbsolutePath())
    return OS.get_user_data_dir()


func _file_size(p: String) -> int:
    if not FileAccess.file_exists(p):
        return 0
    var f := FileAccess.open(p, FileAccess.READ)
    return f.get_length() if f else 0


func _on_pressed() -> void:
    if state == IDLE:
        _download()
    elif state == READY:
        _install()


func _download() -> void:
    # purani update files hata do
    var folder := path.get_base_dir()
    for f in DirAccess.get_files_at(folder):
        if f.begins_with("update-"):
            DirAccess.remove_absolute(folder.path_join(f))
    down = HTTPRequest.new()
    down.use_threads = true
    down.download_chunk_size = 262144
    down.download_file = path + ".part"
    add_child(down)
    down.request_completed.connect(_on_downloaded)
    if down.request(apk_url, ["User-Agent: shadows-of-pakistan"]) != OK:
        _failed()
        return
    state = DOWNLOADING
    btn.text = "Download shuru..."


func _process(_delta: float) -> void:
    if state != DOWNLOADING or down == null:
        return
    var got := down.get_downloaded_bytes()
    var total := apk_size if apk_size > 0 else down.get_body_size()
    if total > 0:
        var k := clampf(float(got) / float(total), 0.0, 1.0)
        fill.size = Vector2(btn.size.x * k, btn.size.y)
        btn.text = "%.1f / %.1f MB  (%d%%)" % [got / 1048576.0, total / 1048576.0, int(k * 100.0)]
    else:
        btn.text = "%.1f MB" % (got / 1048576.0)


func _on_downloaded(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
    down.queue_free()
    down = null
    var part := path + ".part"
    var complete := apk_size <= 0 or _file_size(part) == apk_size
    if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not complete:
        DirAccess.remove_absolute(part)
        _failed()
        return
    DirAccess.rename_absolute(part, path)
    _ready_to_install()


func _failed() -> void:
    state = IDLE
    fill.size = Vector2.ZERO
    btn.text = "Nahi hua. Dobara dabayein"


func _ready_to_install() -> void:
    state = READY
    fill.size = Vector2(btn.size.x, btn.size.y)
    btn.text = "INSTALL (%d)" % latest


# Android ka installer kholta hai; aakhri "Update" phone khud puchta hai
func _install() -> void:
    if not Engine.has_singleton("AndroidRuntime"):
        OS.shell_open(apk_url)
        return
    var activity = Engine.get_singleton("AndroidRuntime").getActivity()
    var intent_class = JavaClassWrapper.wrap("android.content.Intent")
    var file_class = JavaClassWrapper.wrap("java.io.File")
    var provider = JavaClassWrapper.wrap("androidx.core.content.FileProvider")
    var uri = null
    if intent_class != null and file_class != null and provider != null:
        var authority := str(activity.getPackageName()) + ".fileprovider"
        uri = provider.getUriForFile(activity, authority, file_class.File(path))
    if uri == null:
        btn.text = "Installer nahi khula (FileProvider)"
        return
    var intent = intent_class.Intent()
    intent.setAction(intent_class.ACTION_VIEW)
    intent.setDataAndType(uri, "application/vnd.android.package-archive")
    intent.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
    intent.addFlags(intent_class.FLAG_ACTIVITY_NEW_TASK)
    activity.startActivity(intent)
