# Hospital ilaqa lagata hai. Pehle hospital_update.zip unzip karein.
import os
if not os.path.exists("hospital.gd") or not os.path.exists("assets/models/hospital/general-hospital.glb"):
    raise SystemExit("pehle hospital_update.zip unzip karein")
city = open("city.gd").read()
main = open("main.gd").read()
if "hospital.gd" in city:
    raise SystemExit("pehle se laga hua hai")
a = '    elif preload("res://ghar.gd").wants('
m = '    add_child(preload("res://weapons_menu.gd").new())\n'
if city.count(a) != 1 or main.count(m) != 1:
    raise SystemExit("jagah nahi mili, kuch nahi badla")
city = city.replace(a, '''    elif city_id == 0 and preload("res://hospital.gd").SPOTS.has(spot):
        _mesh_box(Vector3(bx, 0, bz), platform, walk_mat, null, true)
        _solid(Vector3(bx, 0, bz), platform)
        preload("res://hospital.gd").build(self, bx, bz, spot)
''' + a)
open("city.gd", "w").write(city)
open("main.gd", "w").write(main.replace(m, m + '    add_child(preload("res://hospital.gd").new())\n'))
if os.path.exists("ambulance.gd"):
    s = open("ambulance.gd").read()
    s = s.replace("Vector3(-91.5, 0.08, -60.0)", "Vector3(-65.0, 0.08, -36.5)")   # darwaze ke saamne
    s = s.replace("_hospital_spot() + Vector3(3.6, 0, 0)", "_hospital_spot() + Vector3(7.0, 0, -4.5)")
    open("ambulance.gd", "w").write(s)
c = open("CREDITS.md").read() if os.path.exists("CREDITS.md") else "# Credits\n"
if "Hospital models" not in c:
    open("CREDITS.md", "w").write(c + "\nHospital models by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0, trimmed for mobile\n")
print("OK")
