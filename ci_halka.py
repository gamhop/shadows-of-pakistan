#!/usr/bin/env python3
# GitHub build mein bikes, gaariyon aur kamron ke triangles kam karta hai.
# Texture wale, hilne wale (skin/morph) aur chhote hisse waise hi rehte hain.
# Repo ki asal files par asar sirf tab hoga jab aap ise khud apne phone par chalayen.
import json, struct, heapq, os, re, sys, hashlib, shutil
import numpy as np

RATIO = 0.5
PICK = re.compile(r"(motorcycle|bike|scooter|chopper|cafe-racer|room|conservatory|supercar|sedan|police_car|tank|cannon|trike|humvee|suv|pickup)")
SKIP = re.compile(r"helmet")
TYPES = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

def decimate(V,F,ratio):
    key,inv=np.unique(np.round(V,4),axis=0,return_inverse=True)
    P=[p.astype(float) for p in key];F=inv.reshape(-1)[F]
    F=[list(f) for f in F if len(set(f))==3];target=int(len(F)*ratio)
    Q=[np.zeros((4,4)) for _ in P];VF=[set() for _ in P];E={}
    def nrm(a,b,c): return np.cross(b-a,c-a)
    for i,f in enumerate(F):
        a,b,c=(P[x] for x in f);m=nrm(a,b,c);L=np.linalg.norm(m)
        for k in range(3):
            VF[f[k]].add(i);E.setdefault(tuple(sorted((f[k],f[(k+1)%3]))),[]).append(i)
        if L>0:
            u=m/L;q=np.append(u,-u@a);K=np.outer(q,q)*L
            for x in f: Q[x]+=K
    for (a,b),fs in E.items():
        if len(fs)==1:
            f=F[fs[0]];m=nrm(*(P[x] for x in f));e=P[b]-P[a];u=np.cross(e,m);L=np.linalg.norm(u)
            if L>0:
                u/=L;q=np.append(u,-u@P[a]);K=np.outer(q,q)*(e@e)*50;Q[a]+=K;Q[b]+=K
    ver=[0]*len(P);alive=[True]*len(F);count=len(F);H=[]
    def push(a,b):
        K=Q[a]+Q[b];best=None
        for p in (P[a],P[b],(P[a]+P[b])/2):
            h=np.append(p,1);c=h@K@h
            if best is None or c<best[0]: best=(c,p)
        heapq.heappush(H,(best[0],a,b,ver[a],ver[b],tuple(best[1])))
    for a,b in E: push(a,b)
    while count>target and H:
        c,a,b,va,vb,p=heapq.heappop(H)
        if ver[a]!=va or ver[b]!=vb: continue
        p=np.array(p);ok=True
        for i in VF[a]^VF[b]:
            f=F[i];old=nrm(*(P[x] for x in f));new=nrm(*(p if x in (a,b) else P[x] for x in f))
            if old@new<=0.2*np.linalg.norm(old)*np.linalg.norm(new): ok=False;break
        if not ok: continue
        P[a]=p;Q[a]=Q[a]+Q[b];ver[a]+=1;ver[b]+=1
        for i in list(VF[b]):
            f=F[i]
            if a in f:
                alive[i]=False;count-=1
                for x in f: VF[x].discard(i)
            else:
                f[f.index(b)]=a;VF[a].add(i)
        VF[b]=set()
        for x in {x for i in VF[a] for x in F[i]}-{a}: push(a,x)
    return np.array(P),np.array([F[i] for i in range(len(F)) if alive[i]]).reshape(-1,3)

def normals(V, F):
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    unit = fn / np.maximum(np.linalg.norm(fn, axis=1), 1e-20)[:, None]
    near = [[] for _ in V]
    for i, f in enumerate(F):
        for x in f:
            near[x].append(i)
    seen, pos, nor, idx = {}, [], [], []
    for i, f in enumerate(F):
        for x in f:
            ids = np.array(near[x])
            n = fn[ids[unit[ids] @ unit[i] > 0.76]].sum(0)
            L = np.linalg.norm(n)
            n = n / L if L > 0 else np.array([0.0, 1.0, 0.0])
            key = (int(x), tuple(np.round(n, 3)))
            if key not in seen:
                seen[key] = len(pos)
                pos.append(V[x])
                nor.append(n)
            idx.append(seen[key])
    return np.array(pos, np.float32), np.array(nor, np.float32), np.array(idx, np.uint32)


def shrink(path):
    d = open(path, "rb").read()
    n = struct.unpack("<I", d[12:16])[0]
    j = json.loads(d[20:20 + n])
    blob = bytearray(d[28 + n:])
    old = bytes(blob)
    if j.get("extensionsRequired"):
        return None

    def acc(i):
        a = j["accessors"][i]
        bv = j["bufferViews"][a["bufferView"]]
        t, w = TYPES[a["componentType"]], WIDTH[a["type"]]
        size = w * t().itemsize
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = bv.get("byteStride", 0) or size
        raw = np.frombuffer(old, np.uint8, offset=start, count=step * (a["count"] - 1) + size)
        rows = raw[np.arange(a["count"])[:, None] * step + np.arange(size)]
        return np.frombuffer(rows.tobytes(), t).reshape(a["count"], w)

    def add(arr, kind, ctype, target):
        while len(blob) % 4:
            blob.append(0)
        j["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": arr.nbytes, "target": target})
        blob.extend(arr.tobytes())
        a = {"bufferView": len(j["bufferViews"]) - 1, "componentType": ctype, "count": len(arr), "type": kind}
        if kind == "VEC3":
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        j["accessors"].append(a)
        return len(j["accessors"]) - 1

    before = after = 0
    for mesh in j["meshes"]:
        for p in mesh["primitives"]:
            if p.get("mode", 4) != 4 or "indices" not in p:
                continue
            F = acc(p["indices"]).reshape(-1, 3).astype(int)
            before += len(F)
            if set(p["attributes"]) - {"POSITION", "NORMAL"} or "targets" in p or len(F) < 100:
                after += len(F)
                continue
            V = acc(p["attributes"]["POSITION"]).astype(float)
            unit = max(float(np.ptp(V, axis=0).max()), 1e-9)
            V2, F2 = decimate(V / unit, F, RATIO)
            if len(F2) == 0:
                after += len(F)
                continue
            pos, nor, idx = normals(V2, F2)
            p["attributes"] = {"POSITION": add((pos * unit).astype(np.float32), "VEC3", 5126, 34962),
                               "NORMAL": add(nor, "VEC3", 5126, 34962)}
            p["indices"] = add(idx, "SCALAR", 5125, 34963)
            after += len(F2)
    j["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(j, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob += b"\0" * (-len(blob) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    return before, after


files = sys.argv[1:] or ["assets/models/" + f for f in sorted(os.listdir("assets/models"))
                         if f.endswith(".glb") and PICK.search(f) and not SKIP.search(f)]
# halki ki hui files .godot ke andar yaad rehti hain (GitHub cache), har build par dobara mehnat nahi.
# Model ya yeh script badle to naam badal jata hai aur dobara banti hai.
KEEP = ".godot/halka"
os.makedirs(KEEP, exist_ok=True)
with open(__file__, "rb") as f:
    SCRIPT = f.read()

for path in files:
    try:
        with open(path, "rb") as f:
            saved = os.path.join(KEEP, hashlib.md5(SCRIPT + f.read()).hexdigest() + ".glb")
        if os.path.exists(saved):
            shutil.copyfile(saved, path)
            print(path, "pehle se halka", flush=True)
            continue
        r = shrink(path)
        if r is not None:
            shutil.copyfile(path, saved + ".tmp")
            os.replace(saved + ".tmp", saved)
        print(path, "triangles:", r, flush=True)
    except Exception as e:
        print("::warning::halka nahi hua:", path, e, flush=True)
