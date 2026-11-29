import io
import json
import os
import re
import struct
import fitz  # pymupdf
from PIL import Image

PDF_PATH = r"d:\project\aljumlani\فاتورتي المتواضعة.pdf"
OUT_DIR = r"d:\project\aljumlani\extracted_3d"
IMG_DIR = os.path.join(OUT_DIR, "images")
GLB_DIR = os.path.join(OUT_DIR, "models")

os.makedirs(IMG_DIR, exist_ok=True)
os.makedirs(GLB_DIR, exist_ok=True)


def sanitize_filename(name: str) -> str:
    return re.sub(r"[^A-Za-z0-9_-]+", "_", name).strip("_")


def build_glb_from_images(front_img: Image.Image, back_img: Image.Image, out_path: str) -> None:
    """Build a valid glTF 2.0 binary (.glb) 3D box with front & back textures."""
    # Create a 1024x512 texture atlas:
    # Left half [0..512, 0..512] = front (product)
    # Right half [512..1024, 0..512] = back (packaging)
    atlas = Image.new("RGBA", (1024, 512), (248, 249, 250, 255))

    def fit_square(img: Image.Image, size: int = 512) -> Image.Image:
        rgba = img.convert("RGBA")
        canvas = Image.new("RGBA", (size, size), (255, 255, 255, 255))
        rgba.thumbnail((size - 24, size - 24), Image.Resampling.LANCZOS)
        ox = (size - rgba.width) // 2
        oy = (size - rgba.height) // 2
        canvas.paste(rgba, (ox, oy), rgba)
        return canvas

    atlas.paste(fit_square(front_img, 512), (0, 0))
    atlas.paste(fit_square(back_img, 512), (512, 0))

    # Paint a 4x4 neutral light-gray border swatch at top-left pixel (0,0) for side faces
    for y in range(4):
        for x in range(4):
            atlas.putpixel((x, y), (235, 238, 242, 255))

    png_buf = io.BytesIO()
    atlas.save(png_buf, format="PNG", optimize=True)
    png_bytes = png_buf.getvalue()

    # Box dimensions
    hx, hy, hz = 0.42, 0.50, 0.06

    # 24 vertices (4 per face) with positions, normals, and UVs
    # Front (+Z): UV x in [0.01, 0.49]
    # Back  (-Z): UV x in [0.51, 0.99]
    # Sides: UV in [0.001, 0.003] (samples the neutral border swatch)
    positions = [
        # Front (+Z)
        -hx, -hy,  hz,   hx, -hy,  hz,   hx,  hy,  hz,  -hx,  hy,  hz,
        # Back (-Z)
         hx, -hy, -hz,  -hx, -hy, -hz,  -hx,  hy, -hz,   hx,  hy, -hz,
        # Right (+X)
         hx, -hy,  hz,   hx, -hy, -hz,   hx,  hy, -hz,   hx,  hy,  hz,
        # Left (-X)
        -hx, -hy, -hz,  -hx, -hy,  hz,  -hx,  hy,  hz,  -hx,  hy, -hz,
        # Top (+Y)
        -hx,  hy,  hz,   hx,  hy,  hz,   hx,  hy, -hz,  -hx,  hy, -hz,
        # Bottom (-Y)
        -hx, -hy, -hz,   hx, -hy, -hz,   hx, -hy,  hz,  -hx, -hy,  hz,
    ]
    normals = [
        0, 0, 1,   0, 0, 1,   0, 0, 1,   0, 0, 1,
        0, 0,-1,   0, 0,-1,   0, 0,-1,   0, 0,-1,
        1, 0, 0,   1, 0, 0,   1, 0, 0,   1, 0, 0,
       -1, 0, 0,  -1, 0, 0,  -1, 0, 0,  -1, 0, 0,
        0, 1, 0,   0, 1, 0,   0, 1, 0,   0, 1, 0,
        0,-1, 0,   0,-1, 0,   0,-1, 0,   0,-1, 0,
    ]
    # glTF UV: (0,0) top-left, (1,1) bottom-right
    uvs = [
        # Front (+Z)
        0.01, 0.99,  0.49, 0.99,  0.49, 0.01,  0.01, 0.01,
        # Back (-Z)
        0.51, 0.99,  0.99, 0.99,  0.99, 0.01,  0.51, 0.01,
        # Sides (neutral swatch)
        0.001, 0.003,  0.003, 0.003,  0.003, 0.001,  0.001, 0.001,
        0.001, 0.003,  0.003, 0.003,  0.003, 0.001,  0.001, 0.001,
        0.001, 0.003,  0.003, 0.003,  0.003, 0.001,  0.001, 0.001,
        0.001, 0.003,  0.003, 0.003,  0.003, 0.001,  0.001, 0.001,
    ]
    indices = []
    for f in range(6):
        b = f * 4
        indices.extend([b, b + 1, b + 2, b, b + 2, b + 3])

    pos_bytes = struct.pack(f"<{len(positions)}f", *positions)
    norm_bytes = struct.pack(f"<{len(normals)}f", *normals)
    uv_bytes = struct.pack(f"<{len(uvs)}f", *uvs)
    idx_bytes = struct.pack(f"<{len(indices)}H", *indices)

    def pad4(b: bytes) -> bytes:
        rem = len(b) % 4
        return b if rem == 0 else b + b"\x00" * (4 - rem)

    # Concatenate binary buffer
    offset = 0
    pos_off = offset; offset += len(pos_bytes)
    norm_off = offset; offset += len(norm_bytes)
    uv_off = offset; offset += len(uv_bytes)
    idx_off = offset; offset += len(idx_bytes)
    png_off = offset; offset += len(png_bytes)
    bin_blob = pad4(pos_bytes + norm_bytes + uv_bytes + idx_bytes + png_bytes)

    gltf = {
        "asset": {"version": "2.0", "generator": "Masar-3D-Builder"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0}],
        "meshes": [
            {
                "primitives": [
                    {
                        "attributes": {
                            "POSITION": 0,
                            "NORMAL": 1,
                            "TEXCOORD_0": 2,
                        },
                        "indices": 3,
                        "material": 0,
                    }
                ]
            }
        ],
        "materials": [
            {
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": 0},
                    "metallicFactor": 0.05,
                    "roughnessFactor": 0.55,
                },
                "doubleSided": True,
            }
        ],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 33071, "wrapT": 33071}],
        "images": [{"bufferView": 4, "mimeType": "image/png"}],
        "bufferViews": [
            {"buffer": 0, "byteOffset": pos_off, "byteLength": len(pos_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": norm_off, "byteLength": len(norm_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": uv_off, "byteLength": len(uv_bytes), "target": 34962},
            {"buffer": 0, "byteOffset": idx_off, "byteLength": len(idx_bytes), "target": 34963},
            {"buffer": 0, "byteOffset": png_off, "byteLength": len(png_bytes)},
        ],
        "accessors": [
            {
                "bufferView": 0,
                "componentType": 5126,
                "count": 24,
                "type": "VEC3",
                "min": [-hx, -hy, -hz],
                "max": [hx, hy, hz],
            },
            {"bufferView": 1, "componentType": 5126, "count": 24, "type": "VEC3"},
            {"bufferView": 2, "componentType": 5126, "count": 24, "type": "VEC2"},
            {"bufferView": 3, "componentType": 5123, "count": 36, "type": "SCALAR"},
        ],
        "buffers": [{"byteLength": len(bin_blob)}],
    }

    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    rem = len(json_bytes) % 4
    if rem:
        json_bytes += b" " * (4 - rem)

    total_len = 12 + 8 + len(json_bytes) + 8 + len(bin_blob)
    with open(out_path, "wb") as f:
        # GLB Header
        f.write(struct.pack("<III", 0x46546C67, 2, total_len))
        # JSON Chunk
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        # BIN Chunk
        f.write(struct.pack("<II", len(bin_blob), 0x004E4942))
        f.write(bin_blob)


def extract_all():
    doc = fitz.open(PDF_PATH)
    catalog = []
    global_idx = 0

    for page_num in range(len(doc)):
        page = doc[page_num]
        img_infos = page.get_image_info(xrefs=True)

        # Collect valid product/packaging images (skip tiny badge icons < 16px)
        valid_imgs = []
        for info in img_infos:
            xref = info.get("xref", 0)
            if not xref:
                continue
            x0, y0, x1, y1 = info["bbox"]
            if (x1 - x0) < 16 or (y1 - y0) < 16:
                continue
            valid_imgs.append({
                "xref": xref,
                "x0": x0,
                "y0": y0,
                "x1": x1,
                "y1": y1,
                "xc": (x0 + x1) / 2.0,
                "yc": (y0 + y1) / 2.0,
                "area": (x1 - x0) * (y1 - y0),
            })

        # Cluster images into rows by vertical center yc (within 30pt)
        valid_imgs.sort(key=lambda im: im["yc"])
        clusters = []
        for im in valid_imgs:
            if clusters and abs(im["yc"] - clusters[-1]["yc_avg"]) < 30:
                c = clusters[-1]
                c["imgs"].append(im)
                c["yc_avg"] = sum(i["yc"] for i in c["imgs"]) / len(c["imgs"])
                c["y0"] = min(c["y0"], im["y0"])
                c["y1"] = max(c["y1"], im["y1"])
            else:
                clusters.append({
                    "imgs": [im],
                    "yc_avg": im["yc"],
                    "y0": im["y0"],
                    "y1": im["y1"],
                })

        for c in clusters:
            global_idx += 1
            clip = fitz.Rect(0, max(0, c["y0"] - 8), 200, c["y1"] + 8)
            txt = " ".join(page.get_text("text", clip=clip).split())
            m = re.search(r"\b(J[A-Z]\d{3}|JOKADE\s+\w+\s+\w+)\b", txt)
            code = sanitize_filename(m.group(1)) if m else f"ITEM_{global_idx:02d}"
            num_m = re.match(r"^(\d+)\b", txt)
            row_no = int(num_m.group(1)) if num_m else global_idx

            prod_imgs = [i for i in c["imgs"] if i["xc"] < 185]
            box_imgs = [i for i in c["imgs"] if i["xc"] >= 185]

            prefix = f"{row_no:02d}_{code}"
            prod_path = None
            box_path = None
            prod_pil = None
            box_pil = None

            if prod_imgs:
                xref = sorted(prod_imgs, key=lambda t: t["area"], reverse=True)[0]["xref"]
                img_dict = doc.extract_image(xref)
                prod_pil = Image.open(io.BytesIO(img_dict["image"]))
                prod_path = os.path.join(IMG_DIR, f"{prefix}_product.png")
                prod_pil.save(prod_path, format="PNG")

            if box_imgs:
                xref = sorted(box_imgs, key=lambda t: t["area"], reverse=True)[0]["xref"]
                img_dict = doc.extract_image(xref)
                box_pil = Image.open(io.BytesIO(img_dict["image"]))
                box_path = os.path.join(IMG_DIR, f"{prefix}_packaging.png")
                box_pil.save(box_path, format="PNG")

            glb_path = None
            if prod_pil is not None or box_pil is not None:
                front = prod_pil or box_pil
                back = box_pil or prod_pil
                glb_path = os.path.join(GLB_DIR, f"{prefix}.glb")
                build_glb_from_images(front, back, glb_path)

            catalog.append({
                "no": row_no,
                "code": code,
                "description": txt,
                "product_image": prod_path,
                "packaging_image": box_path,
                "glb_model": glb_path,
            })

    index_path = os.path.join(OUT_DIR, "catalog_index.json")
    with open(index_path, "w", encoding="utf-8") as f:
        json.dump(catalog, f, ensure_ascii=False, indent=2)

    print(f"DONE: {len(catalog)} items processed.")
    print(f"Images saved to: {IMG_DIR}")
    print(f"3D GLB models saved to: {GLB_DIR}")
    print(f"Index saved to: {index_path}")


if __name__ == "__main__":
    extract_all()
