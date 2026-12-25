extends CanvasLayer

# App ke andar update: nayi build ho to UPDATE button, dabane par usi button mein
# download ki progress, phir INSTALL. Download Android ka apna DownloadManager karta
# hai, is liye game band karne par bhi chalta rehta hai.
# Koi token nahi chahiye (releases repo public hai). Yahan token KABHI na daalein.

const BuildInfo := preload("res://build_info.gd")
const API := "https://api.github.com/repos/gamhop/shadows-of-pakistan-release/releases/latest"

enum { IDLE, DOWNLOADING, SYSTEM, READY }
const CFG := "user://update.cfg"    # kaunsi file download ho rahi thi

var btn: Button
var check_http: HTTPRequest
var fill: ColorRect
var apk_url := ""
var apk_size := 0
var latest := 0
var state := IDLE
var down: HTTPRequest
var path := ""
var last_got := 0
var still := 0.0      # kitni der se download aage nahi barha
var tick := 0.0
var why := ""          # Android wala download kyun nahi chala (screen par dikhta hai)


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
    check_http = HTTPRequest.new()
    check_http.timeout = 30.0
    add_child(check_http)
    check_http.request_completed.connect(_on_checked)
    btn.visible = true
    _check()


func _check() -> void:
    if check_http == null or state != IDLE:
        return
    var err := check_http.request(API, ["User-Agent: shadows-of-pakistan", "Accept: application/vnd.github+json"])
    if err == OK:
        btn.text = "Check ho raha hai..."
    elif err != ERR_BUSY:
        btn.text = "Check nahi hua. Dobara"


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        btn.text = "Check nahi hua (%d/%d). Dobara" % [result, code]
        return
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not (data is Dictionary):
        btn.text = "Check nahi hua. Dobara"
        return
    latest = int(str(data.get("tag_name", "")).trim_prefix("build-"))
    var mine := int(str(BuildInfo.BUILD).get_slice("-", 0))
    if latest <= mine:
        btn.text = "Naya update nahi. CHECK UPDATE"
        _clean(_folder())       # install ho chuki, purani files hata do
        return
    for a in data.get("assets", []):
        if str(a.get("name", "")).ends_with(".apk"):
            apk_url = str(a.get("browser_download_url", ""))
            apk_size = int(a.get("size", 0))
    if apk_url == "":
        btn.text = "APK abhi nahi aayi. Dobara"
        return
    btn.text = "UPDATE (%d)  %.0f MB" % [latest, apk_size / 1048576.0]
    # pehle se shuru ki hui download?
    var cfg := ConfigFile.new()
    if cfg.load(CFG) == OK and int(cfg.get_value("update", "build", 0)) == latest:
        path = _folder().path_join(str(cfg.get_value("update", "file", "")))
        if apk_size > 0 and _file_size(path) == apk_size:
            _ready_to_install()
        else:
            state = SYSTEM
            btn.text = "Download jari hai..."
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


func _clean(folder: String) -> void:
    for f in DirAccess.get_files_at(folder):
        if f.begins_with("update-"):
            DirAccess.remove_absolute(folder.path_join(f))


func _on_pressed() -> void:
    if apk_url == "":
        _check()
    elif state == IDLE or (state == SYSTEM and still > 30.0):
        _download()
    elif state == READY:
        _install()


func _download() -> void:
    # wajah dikh chuki thi: ab dabane par browser se
    if why != "":
        why = ""
        OS.shell_open(apk_url)
        btn.text = "Browser mein download khola"
        return
    var folder := _folder()
    _clean(folder)
    var file_name := "update-%d-%d.apk" % [latest, int(Time.get_unix_time_from_system())]
    path = folder.path_join(file_name)
    last_got = 0
    still = 0.0
    fill.size = Vector2.ZERO
    if _system_download():
        var cfg := ConfigFile.new()
        cfg.set_value("update", "build", latest)
        cfg.set_value("update", "file", file_name)
        cfg.save(CFG)
        state = SYSTEM
        btn.text = "Download shuru..."
        return
    # pehle wajah dikhao (screenshot ke liye); dobara dabane par browser
    state = IDLE
    btn.add_theme_font_size_override("font_size", 24)
    btn.text = "FAIL: " + why


# Android ke DownloadManager ko kaam de do (notification mein bhi progress)
func _system_download() -> bool:
    why = ""
    if apk_size <= 0:
        return _fail_at("1 size nahi mila")
    if not Engine.has_singleton("AndroidRuntime"):
        return _fail_at("2 AndroidRuntime nahi")
    var activity = Engine.get_singleton("AndroidRuntime").getActivity()
    if activity == null:
        return _fail_at("3 activity nahi")
    var uri_class = JavaClassWrapper.wrap("android.net.Uri")
    var file_class = JavaClassWrapper.wrap("java.io.File")
    var request_class = JavaClassWrapper.wrap("android.app.DownloadManager$Request")
    var manager = activity.getSystemService("download")
    if uri_class == null or file_class == null:
        return _fail_at("4 Uri/File class nahi")
    if request_class == null:
        return _fail_at("5 Request class nahi")
    if manager == null:
        return _fail_at("6 manager nahi")
    var source = uri_class.parse(apk_url)
    if source == null:
        return _fail_at("7 link parse nahi hua")
    var request = request_class.call("Request", source)
    if request == null:
        request = request_class.call("DownloadManager$Request", source)
    if request == null:
        return _fail_at("8 Request nahi bani")
    var file = file_class.File(path)
    if file == null:
        return _fail_at("9 file nahi bani")
    request.setDestinationUri(uri_class.fromFile(file))
    var e1 := _java_error()
    request.setMimeType("application/vnd.android.package-archive")
    request.setNotificationVisibility(1)    # download ke baad bhi notification rahe
    var id = manager.enqueue(request)
    if id == null or int(id) <= 0:
        return _fail_at("10 enqueue %s %s %s" % [str(id), e1, _java_error()])
    return true


func _fail_at(text: String) -> bool:
    why = text.strip_edges()
    print("update download: ", why)
    return false


# Java ki aakhri ghalti (agar Godot batata ho)
func _java_error() -> String:
    if not JavaClassWrapper.has_method("get_exception"):
        return ""
    var e = JavaClassWrapper.call("get_exception")
    return "" if e == null else str(e.toString()).left(90)


func _show_progress(got: int, total: int, note: String) -> void:
    var k := clampf(float(got) / float(total), 0.0, 1.0)
    fill.size = Vector2(btn.size.x * k, btn.size.y)
    btn.text = "%.1f / %.1f MB  (%d%%)%s" % [got / 1048576.0, total / 1048576.0, int(k * 100.0), note]


func _process(delta: float) -> void:
    if state == DOWNLOADING and down != null:
        var total := apk_size if apk_size > 0 else down.get_body_size()
        if total > 0:
            _show_progress(down.get_downloaded_bytes(), total, " *")
        else:
            btn.text = "%.1f MB" % (down.get_downloaded_bytes() / 1048576.0)
        return
    if state != SYSTEM:
        return
    tick += delta
    if tick < 0.5:
        return
    var step := tick
    tick = 0.0
    var got := _file_size(path)
    if got == apk_size:
        _ready_to_install()
        return
    if got != last_got:
        still = 0.0
        last_got = got
    else:
        still += step
    if still > 30.0:
        btn.text = "Ruka hua. Dobara dabayein"
    else:
        _show_progress(got, apk_size, "")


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
