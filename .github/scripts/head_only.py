"""Keep only the head of a skinned glTF character: triangles whose vertices are all driven mostly by the head or neck."""
import json, struct, sys, os

src, dst = sys.argv[1], sys.argv[2]
g = json.load(open(src))
base = os.path.dirname(src)
buf = bytearray(open(os.path.join(base, g["buffers"][0]["uri"]), "rb").read())
SIZES = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
FMT = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def read(ai):
    a = g["accessors"][ai]
    bv = g["bufferViews"][a["bufferView"]]
    n, c, ct = a["count"], NCOMP[a["type"]], a["componentType"]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    stride = bv.get("byteStride", SIZES[ct] * c)
    out = []
    for i in range(n):
        p = off + i * stride
        v = struct.unpack_from("<" + FMT[ct] * c, buf, p)
        if a.get("normalized") and ct in (5121, 5123):
            v = tuple(x / (255.0 if ct == 5121 else 65535.0) for x in v)
        out.append(v)
    return out


skin = g["skins"][0]
names = [g["nodes"][j].get("name", "") for j in skin["joints"]]
keep_bones = {i for i, n in enumerate(names) if n in ("Head", "neck_01")}
# the body mesh is the biggest one
best = max(range(len(g["meshes"])), key=lambda m: g["accessors"][g["meshes"][m]["primitives"][0]["attributes"]["POSITION"]]["count"])
prim = g["meshes"][best]["primitives"][0]
J = read(prim["attributes"]["JOINTS_0"])
W = read(prim["attributes"]["WEIGHTS_0"])
dom = [J[i][max(range(4), key=lambda k: W[i][k])] for i in range(len(J))]
idx = [t[0] for t in read(prim["indices"])]
tris = [idx[i:i + 3] for i in range(0, len(idx), 3)]
kept = [t for t in tris if all(dom[v] in keep_bones for v in t)]
flat = [v for t in kept for v in t]
data = struct.pack("<" + "I" * len(flat), *flat)
while len(buf) % 4:
    buf.append(0)
off = len(buf)
buf += data
g["bufferViews"].append({"buffer": 0, "byteOffset": off, "byteLength": len(data), "target": 34963})
g["accessors"].append({"bufferView": len(g["bufferViews"]) - 1, "componentType": 5125, "count": len(flat), "type": "SCALAR"})
prim["indices"] = len(g["accessors"]) - 1
g["meshes"][best]["name"] = "Head"
binname = os.path.basename(dst).replace(".gltf", ".bin")
g["buffers"][0] = {"uri": binname, "byteLength": len(buf)}
open(os.path.join(os.path.dirname(dst), binname), "wb").write(buf)
json.dump(g, open(dst, "w"))
print("head: kept %d of %d triangles from %s" % (len(kept), len(tris), g["meshes"][best]["name"]))
