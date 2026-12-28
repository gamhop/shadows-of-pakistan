extends CanvasLayer

# App ke andar update: Settings mein EK button. Dabao: aakhri build check hoti hai aur
# download shuru; mukammal ho to usi button se INSTALL. Nayi build ho to Settings par
# laal nishan. Download Android ka DownloadManager karta hai (game band ho to bhi).
# Koi token nahi chahiye (releases repo public hai). Yahan token KABHI na daalein.

const BuildInfo := preload("res://build_info.gd")
const API := "https://api.github.com/repos/gamhop/shadows-of-pakistan-release/releases/latest"
# API ek ghante mein ginti ki baar hi jawab deti hai (403). Tab seedha website se poochte hain.
const WEB := "https://github.com/gamhop/shadows-of-pakistan-release/releases/"
const APK_NAME := "shadows-of-pakistan.apk"

enum { IDLE, DOWNLOADING, SYSTEM, READY }
const CFG := "user://update.cfg"    # kaunsi file download ho rahi thi

var action: Button
var check_http: HTTPRequest
var web_http: HTTPRequest
var web_step := 0
var web_why := ""
var fill: Control             # progress ki patti (chaurai = fill.size.x)
var check_btn: Button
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
var sha := ""          # GitHub ki di hui APK ki pehchaan (SHA-256)
var menu: Node               # settings_menu.gd
var cancel_btn: Button
var dl_id := -1              # Android download ka number
var dot: Panel               # Settings button par laal nishan
var want := false            # button dabaya gaya: check ke baad download shuru karo
var last_check := 0
const CHECK_EVERY_MS := 10 * 60 * 1000


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    action = Button.new()
    action.text = "CHECK UPDATE"
    action.focus_mode = Control.FOCUS_NONE
    action.clip_text = true
    action.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY    # ghalti poori nazar aaye
    action.custom_minimum_size = Vector2(480, 68)    # pehle jaisa chhota gol button
    action.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    action.add_theme_font_size_override("font_size", 26)
    for st in ["normal", "hover", "pressed"]:
        var box := StyleBoxFlat.new()
        box.bg_color = Color(1.0, 0.6, 0.15, 0.7) if st == "pressed" else Color(0.04, 0.06, 0.09, 0.38)
        box.border_color = Color.WHITE if st == "pressed" else Color(1, 1, 1, 0.5)
        box.set_border_width_all(3)
        box.set_corner_radius_all(34)
        action.add_theme_stylebox_override(st, box)
    action.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    action.pressed.connect(_on_pressed)
    fill = Control.new()                         # progress ki patti, gol button ke andar
    fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    fill.draw.connect(_draw_fill)
    fill.resized.connect(fill.queue_redraw)
    action.add_child(fill)
    cancel_btn = Button.new()
    cancel_btn.text = "X"
    cancel_btn.focus_mode = Control.FOCUS_NONE
    cancel_btn.add_theme_font_size_override("font_size", 30)
    cancel_btn.pressed.connect(_cancel)
    cancel_btn.visible = false
    action.add_child(cancel_btn)
    cancel_btn.anchor_left = 1.0
    cancel_btn.anchor_right = 1.0
    cancel_btn.offset_left = 10.0
    cancel_btn.offset_right = 78.0
    cancel_btn.offset_top = 0.0
    cancel_btn.offset_bottom = 68.0

    check_btn = Button.new()                     # baayen taraf: sirf naya update dekho
    check_btn.text = "CHECK"
    check_btn.focus_mode = Control.FOCUS_NONE
    check_btn.add_theme_font_size_override("font_size", 24)
    for st in ["normal", "hover", "pressed", "disabled"]:
        check_btn.add_theme_stylebox_override(st, action.get_theme_stylebox("pressed" if st == "pressed" else "normal"))
    check_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
    check_btn.pressed.connect(_on_check_pressed)
    action.add_child(check_btn)
    check_btn.offset_left = -130.0
    check_btn.offset_right = -10.0
    check_btn.offset_top = 0.0
    check_btn.offset_bottom = 68.0

    if BuildInfo.BUILD == "dev":
        action.text = "Test build"
        action.disabled = true
        return
    check_http = HTTPRequest.new()
    check_http.timeout = 30.0
    add_child(check_http)
    check_http.request_completed.connect(_on_checked)
    web_http = HTTPRequest.new()
    web_http.timeout = 30.0
    add_child(web_http)
    web_http.request_completed.connect(_on_web)
    _check()


# hari patti button ki gol shakal ke andar hi bharti hai
func _draw_fill() -> void:
    var inset := 3.0                              # safed border ke andar
    var w := action.size.x - inset * 2.0
    var h := action.size.y - inset * 2.0
    var done := minf(fill.size.x - inset, w)
    if done < 2.0 or h <= 0.0:
        return
    var r := minf(34.0 - inset, h / 2.0)
    # 1 pixel chauri pattiyan: har patti gol kinare ke andar tak
    for i in int(done):
        var x := i + 0.5
        var d := maxf(maxf(r - x, x - (w - r)), 0.0)
        var cut := r - sqrt(maxf(r * r - d * d, 0.0))
        fill.draw_rect(Rect2(inset + i, inset + cut, 1.0, h - cut * 2.0), Color(0.2, 0.85, 0.35, 0.45))


func _on_check_pressed() -> void:
    if state != IDLE:
        return
    why = ""
    want = false
    action.add_theme_font_size_override("font_size", 26)
    _check()


# Settings ki list mein, "SETTINGS" ke neeche, yeh button jodo
func _attach() -> void:
    for c in get_parent().get_children():
        var sc: Script = c.get_script()
        if sc and sc.resource_path == "res://settings_menu.gd":
            menu = c
    if menu == null or menu.get("btn_preset") == null:
        menu = null
        return
    var list: Node = (menu.get("btn_preset") as Button).get_parent()
    if list is GridContainer:
        list = list.get_parent()
    list.add_child(action)
    list.move_child(action, 1)
    var gear: Button = menu.get("gear")
    dot = Panel.new()
    dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var red := StyleBoxFlat.new()
    red.bg_color = Color(1.0, 0.18, 0.12)
    red.set_corner_radius_all(14)
    dot.add_theme_stylebox_override("panel", red)
    dot.visible = false
    gear.add_child(dot)
    dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
    dot.offset_left = -24.0
    dot.offset_right = 2.0
    dot.offset_top = -4.0
    dot.offset_bottom = 22.0


func _check() -> void:
    if check_http == null or state != IDLE:
        return
    var err := check_http.request(API, ["User-Agent: shadows-of-pakistan", "Accept: application/vnd.github+json"])
    if err == OK:
        last_check = Time.get_ticks_msec()
        action.text = "Checking..."
    elif err != ERR_BUSY:
        action.text = "Check failed. Try again"


func _on_checked(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
    if result != HTTPRequest.RESULT_SUCCESS or code != 200:
        _web_check("%d/%d" % [result, code])
        return
    var pressed := want
    want = false
    var data = JSON.parse_string(body.get_string_from_utf8())
    if not (data is Dictionary):
        action.text = "Check failed. Try again"
        return
    latest = int(str(data.get("tag_name", "")).trim_prefix("build-"))
    var mine := int(str(BuildInfo.BUILD).get_slice("-", 0))
    if latest <= mine:
        action.text = "No new update. CHECK UPDATE"
        _clean(_folder())       # install ho chuki, purani files hata do
        return
    for a in data.get("assets", []):
        if str(a.get("name", "")).ends_with(".apk"):
            apk_url = str(a.get("browser_download_url", ""))
            apk_size = int(a.get("size", 0))
            var digest := str(a.get("digest", ""))
            sha = digest.trim_prefix("sha256:") if digest.begins_with("sha256:") else ""
    if apk_url == "":
        action.text = "APK not ready yet. Try again"
        return
    _offer(pressed)


func _offer(pressed: bool) -> void:
    action.text = "UPDATE (%d)  %.0f MB" % [latest, apk_size / 1048576.0]
    if dot != null:
        dot.visible = true
    # pehle se shuru ki hui download?
    var cfg := ConfigFile.new()
    if cfg.load(CFG) == OK and int(cfg.get_value("update", "build", 0)) == latest:
        path = _folder().path_join(str(cfg.get_value("update", "file", "")))
        dl_id = int(cfg.get_value("update", "id", -1))
        if _complete(path):
            _verify()
        else:
            state = SYSTEM
            action.text = "Downloading..."
    if pressed and state == IDLE:
        _download()


# doosra raasta: releases/latest khud ".../tag/build-N" par bhejta hai, phir APK ka size
func _web_check(reason: String) -> void:
    web_why = reason
    web_step = 1
    web_http.max_redirects = 0
    if web_http.request(WEB + "latest", ["User-Agent: shadows-of-pakistan"]) != OK:
        _web_fail()


func _web_fail() -> void:
    want = false
    web_step = 0
    action.text = "Check failed (%s). Try again" % web_why


func _header(headers: PackedStringArray, key: String) -> String:
    for h in headers:
        if h.to_lower().begins_with(key + ":"):
            return h.substr(key.length() + 1).strip_edges()
    return ""


func _on_web(_result: int, code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
    if web_step == 1:
        var target := _header(headers, "location")
        if not target.contains("/tag/build-"):
            _web_fail()
            return
        latest = int(target.get_slice("/tag/build-", 1))
        if latest <= int(str(BuildInfo.BUILD).get_slice("-", 0)):
            want = false
            web_step = 0
            action.text = "No new update. CHECK UPDATE"
            _clean(_folder())
            return
        apk_url = WEB + "download/build-%d/%s" % [latest, APK_NAME]
        web_step = 2
        web_http.max_redirects = 8
        # sirf pehla byte: jawab mein poori file ka size aata hai
        if web_http.request(apk_url, ["User-Agent: shadows-of-pakistan", "Range: bytes=0-0"]) != OK:
            _web_fail()
        return
    var range_text := _header(headers, "content-range")
    if code != 206 or not range_text.contains("/"):
        _web_fail()
        return
    apk_size = int(range_text.get_slice("/", 1))
    sha = ""
    web_step = 0
    var pressed := want
    want = false
    _offer(pressed)


# installer sirf app ke "external files" folder se file parh sakta hai
func _folder() -> String:
    if Engine.has_singleton("AndroidRuntime"):
        var activity = Engine.get_singleton("AndroidRuntime").getActivity()
        var dir = activity.getExternalFilesDir("Download")
        if dir != null:
            return str(dir.getAbsolutePath())
        return "/storage/emulated/0/Android/data/%s/files/Download" % str(activity.getPackageName())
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
    if state == READY:
        _install()
    elif state == SYSTEM:
        if still > 120.0:
            _download()
    elif state == IDLE:
        if why != "":
            _download()       # pichli dafa fail: ab browser se
        else:
            want = true       # pehle aakhri build pucho, phir download
            _check()


func _download() -> void:
    # wajah dikh chuki thi: ab dabane par browser se
    if why != "":
        why = ""
        OS.shell_open(apk_url)
        action.text = "Download opened in browser"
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
        cfg.set_value("update", "id", dl_id)
        cfg.save(CFG)
        state = SYSTEM
        action.text = "Starting download..."
        return
    # pehle wajah dikhao (screenshot ke liye); dobara dabane par browser
    state = IDLE
    action.add_theme_font_size_override("font_size", 24)
    action.text = "FAIL: " + why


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
    # Android khud app ke apne "Download" folder mein rakhe (ijazat ka masla nahi)
    request.setDestinationInExternalFilesDir(activity, "Download", path.get_file())
    var e1 := _java_error()
    request.setMimeType("application/vnd.android.package-archive")
    request.setNotificationVisibility(1)    # download ke baad bhi notification rahe
    var id = manager.enqueue(request)
    if id == null or int(id) <= 0:
        return _fail_at("10 enqueue %s %s %s" % [str(id), e1, _java_error()])
    dl_id = int(id)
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
    return "" if e == null else str(e.toString()).left(220)


func _show_progress(got: int, total: int, note: String) -> void:
    var k := clampf(float(got) / float(total), 0.0, 1.0)
    fill.size = Vector2(action.size.x * k, action.size.y)
    action.text = "%.1f / %.1f MB  (%d%%)%s" % [got / 1048576.0, total / 1048576.0, int(k * 100.0), note]


func _process(delta: float) -> void:
    if menu == null:
        _attach()
    cancel_btn.visible = state == DOWNLOADING or state == SYSTEM
    check_btn.disabled = state != IDLE or check_http == null
    if state == DOWNLOADING and down != null:
        var total := apk_size if apk_size > 0 else down.get_body_size()
        if total > 0:
            _show_progress(down.get_downloaded_bytes(), total, " *")
        else:
            action.text = "%.1f MB" % (down.get_downloaded_bytes() / 1048576.0)
        return
    if state != SYSTEM:
        return
    tick += delta
    if tick < 0.5:
        return
    var step := tick
    tick = 0.0
    if _complete(path):
        _verify()
        return
    var got := _file_size(path)
    # Android shuru mein hi poori jagah gher leta hai: asal progress andar se dekho
    if got == apk_size:
        got = _written(path)
    if got != last_got:
        still = 0.0
        last_got = got
    else:
        still += step
    if still > 120.0:
        action.text = "Stalled. Tap again"
    else:
        _show_progress(got, apk_size, "")


# APK poori tab hai jab size sahi ho AUR aakhir mein zip ka end-record likha ja chuka ho
func _complete(p: String) -> bool:
    if apk_size < 22 or _file_size(p) != apk_size:
        return false
    var f := FileAccess.open(p, FileAccess.READ)
    if f == null:
        return false
    f.seek(apk_size - 22)
    var tail := f.get_buffer(4)
    return tail == PackedByteArray([0x50, 0x4B, 0x05, 0x06])


# andaza: file mein kahan tak data aa chuka hai (baqi hissa sifar hota hai)
func _written(p: String) -> int:
    var f := FileAccess.open(p, FileAccess.READ)
    if f == null:
        return 0
    var lo := 0
    var hi := apk_size
    while hi - lo > 65536:
        var mid := (lo + hi) / 2
        f.seek(mid)
        var chunk := f.get_buffer(16384)
        if chunk.count(0) == chunk.size():
            hi = mid
        else:
            lo = mid
    return lo


# install se pehle: kharab ya adhoori file kabhi install par na jaye
func _verify() -> void:
    if sha != "" and FileAccess.get_sha256(path).to_lower() != sha.to_lower():
        DirAccess.remove_absolute(path)
        DirAccess.remove_absolute(CFG)
        _failed()
        action.text = "File was damaged. Tap again"
        return
    _ready_to_install()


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
    action.text = "Failed. Tap again"


# download band karo aur adhoori file hata do
func _cancel() -> void:
    if state == DOWNLOADING and down != null:
        down.cancel_request()
        down.queue_free()
        down = null
        DirAccess.remove_absolute(path + ".part")
    elif state == SYSTEM:
        if dl_id > 0 and Engine.has_singleton("AndroidRuntime"):
            var activity = Engine.get_singleton("AndroidRuntime").getActivity()
            var manager = activity.getSystemService("download")
            if manager != null:
                manager.remove(PackedInt64Array([dl_id]))
        DirAccess.remove_absolute(path)
        DirAccess.remove_absolute(CFG)
    dl_id = -1
    state = IDLE
    still = 0.0
    fill.size = Vector2.ZERO
    cancel_btn.visible = false
    action.text = "Cancelled. UPDATE (%d)" % latest


func _ready_to_install() -> void:
    state = READY
    fill.size = Vector2(action.size.x, action.size.y)
    action.text = "INSTALL (%d)" % latest


# game dobara saamne aaye to naya update dekho (10 minute mein ek baar)
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_IN and check_http != null and state == IDLE \
            and Time.get_ticks_msec() - last_check > CHECK_EVERY_MS:
        _check()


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
        action.text = "Installer did not open (FileProvider)"
        return
    var intent = intent_class.Intent()
    intent.setAction(intent_class.ACTION_VIEW)
    intent.setDataAndType(uri, "application/vnd.android.package-archive")
    intent.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
    intent.addFlags(intent_class.FLAG_ACTIVITY_NEW_TASK)
    activity.startActivity(intent)
