"""Refait `humain.npz` : corps, vêtements et poids de MakeHuman, réduits à ce que `humain.py` utilise.

Source : paquet npm `ara3d-data` 1.4.0 (CC0-1.0), qui reprend les ressources de base de MakeHuman (CC0). Voir assets/CREDITS.md.
Usage : npm pack ara3d-data@1.4.0, extraire l'archive, puis python extraire_humain.py <dossier>/package/assets"""
import gzip
import json
import struct
import sys
from pathlib import Path

import numpy as np

ASSETS = Path(sys.argv[1])
TYPES = {"Uint32Array": "<u4", "Float32Array": "<f4", "Uint8Array": "u1", "Uint16Array": "<u2", "Int16Array": "<i2",
         "Int32Array": "<i4", "Int8Array": "i1"}
MORPHS = {"macrodetails/caucasian-male-young": 1.0, "macrodetails/universal-male-young-averagemuscle-averageweight": 0.6,
          "macrodetails/universal-male-young-maxmuscle-averageweight": 0.4}
CLOTHES = {"suit": "outfit_male_casualsuit01", "sweater": "outfit_male_casualsuit02", "shoes": "shoes_shoes06", "eyes": "eyes_low-poly"}
BODY_VERTICES = 13380  # au-delà : gabarits de MakeHuman, pas de peau


def unpack(name):
    data = gzip.decompress((ASSETS / (name + ".pack")).read_bytes())
    size = struct.unpack("<I", data[4:8])[0]
    header = json.loads(data[8:8 + size])
    arrays = {a["name"]: np.frombuffer(data, TYPES[a["type"]], a["length"], 8 + size + a["offset"]) for a in header["arrays"]}
    return header["meta"], arrays


def morph(points):
    meta, data = unpack("targets")
    for name, weight in MORPHS.items():
        start, count, scale = meta["targets"][name]
        part = slice(start, start + count)
        index = np.cumsum(data["idx"][part].astype(np.int64))
        for k, axis in enumerate("xyz"):
            steps = data[axis + "lo"][part].astype(np.uint16) | (data[axis + "hi"][part].astype(np.uint16) << 8)
            # Écarts cumulés sur 16 bits, avec débordement voulu.
            points[index, k] += weight * scale * np.cumsum(steps.astype(np.int64)).astype(np.uint16).astype(np.int16)
    return points


def dress(name, body):
    """Vêtement posé sur le corps : chaque point suit trois points de la peau."""
    meta, data = unpack("proxies/" + name)
    refs, weights, offsets = (data[k].reshape(-1, 3) for k in ("refs", "weights", "offsets"))
    scale = np.ones(3)
    if meta.get("scale"):
        scale = np.array([abs(body[a, k] - body[b, k]) / d if d else 1 for k, (a, b, d) in enumerate(meta["scale"])])
    points = (body[refs] * weights[..., None]).sum(1) + offsets * scale
    faces, at = [], 0
    for size in data["faceSizes"].tolist():
        faces.append(tuple(int(v) for v in data["faceVerts"][at:at + size]))
        at += size
    return points, faces, refs, weights, data["deleteVerts"]


def main():
    meta, data = unpack("base")
    body = morph(data["positions"].reshape(-1, 3).astype(float).copy())
    joints = {name: body[index].mean(0) for name, index in meta["joints"].items()}
    bones = [bone["name"] for bone in meta["bones"]]
    skin = np.zeros((len(body), len(bones)), np.float32)
    skin[np.repeat(np.arange(len(body)), np.diff(data["wOff"].astype(int))), data["wBone"]] = data["wVal"]
    skin /= np.maximum(skin.sum(1, keepdims=True), 1e-6)
    out = {"joint_names": np.array(list(joints)), "joints": np.array(list(joints.values()), np.float32), "bone_names": np.array(bones)}

    def put(name, points, faces, weights):
        top = np.argsort(-weights, 1)[:, :4]
        value = np.take_along_axis(weights, top, 1)
        value /= value.sum(1, keepdims=True)
        out[name + "_points"] = points.astype(np.float32)
        out[name + "_faces"] = np.array([tuple(f) + ((f[-1],) if len(f) == 3 else ()) for f in faces], np.uint16)
        out[name + "_bones"] = top.astype(np.uint8)
        out[name + "_weights"] = (value * 255).round().astype(np.uint8)

    put("body", body[:BODY_VERTICES], [f for f in data["faceVerts"].reshape(-1, 4) if f.max() < BODY_VERTICES], skin[:BODY_VERTICES])
    for name, source in CLOTHES.items():
        points, faces, refs, weights, hidden = dress(source, body)
        follow = (skin[refs] * np.clip(weights, 0, None)[..., None]).sum(1)
        put(name, points, faces, follow / np.maximum(follow.sum(1, keepdims=True), 1e-6))
        out[name + "_hides"] = hidden.astype(np.uint16)
    np.savez_compressed(Path(__file__).with_name("humain.npz"), **out)


if __name__ == "__main__":
    main()
