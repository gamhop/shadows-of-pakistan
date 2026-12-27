#!/usr/bin/env python3
# GitHub build mein: ek jaisi textures sirf ek baar. Har GLB apni andar wali tasveer ke
# bajaye assets/models/shared/ wali mushtarka file ko istemal karta hai.
import glob, hashlib, json, os, struct, sys

root = sys.argv[1] if len(sys.argv) > 1 else "assets/models"
shared = os.path.join(root, "shared")
os.makedirs(shared, exist_ok=True)
EXT = {"image/png": "png", "image/jpeg": "jpg"}
total, names = 0, {}

for path in sorted(glob.glob(os.path.join(root, "*.glb"))):
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    rest = d[20 + n:]
    changed = False
    for img in j.get("images", []):
        if "bufferView" not in img or img.get("mimeType") not in EXT:
            continue
        v = j["bufferViews"][img["bufferView"]]
        start = 8 + v.get("byteOffset", 0)
        data = rest[start:start + v["byteLength"]]
        h = hashlib.md5(data).hexdigest()
        if h not in names:
            kind = "_normal" if "normal" in img.get("name", "").lower() else ""
            names[h] = "t_%s%s.%s" % (h[:12], kind, EXT[img["mimeType"]])
            with open(os.path.join(shared, names[h]), "wb") as f:
                f.write(data)
        img.pop("bufferView")
        img["uri"] = "shared/" + names[h]
        total += 1
        changed = True
    if changed:
        text = json.dumps(j, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        with open(path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 20 + len(text) + len(rest)))
            f.write(struct.pack("<I4s", len(text), b"JSON") + text + rest)

print("textures: %d, alag: %d" % (total, len(names)))
