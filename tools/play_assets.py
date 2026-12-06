"""Gera os assets da ficha da Play Store para um app do apps.json.

Uso:
    python tools/play_assets.py [id]

Saida em dist/<id>/play/:
    icon-512.png         (icone da loja)
    feature-1024x500.png (grafico de destaque)
    capa-vertical.png    (opcional para redes)
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = r"C:\Windows\Fonts"


def font(name, size):
    for f in (os.path.join(FONTS, name), os.path.join(FONTS, "segoeui.ttf"), os.path.join(FONTS, "arial.ttf")):
        if os.path.exists(f):
            try:
                return ImageFont.truetype(f, size)
            except Exception:
                pass
    return ImageFont.load_default()


def load_app(app_id):
    cfg = json.load(open(os.path.join(ROOT, "apps.json"), encoding="utf-8"))
    for a in cfg["apps"]:
        if a["id"] == app_id:
            return a
    raise SystemExit(f"app nao encontrado: {app_id}")


def master_logo(app):
    p = app.get("logoFile") or ""
    if p and not os.path.isabs(p):
        p = os.path.join(ROOT, p)
    if p and os.path.exists(p):
        return Image.open(p).convert("RGB")
    return None


def round_square(img, radius_ratio=0.22):
    w, h = img.size
    r = int(w * radius_ratio)
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=r, fill=255)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(img.convert("RGBA"), (0, 0), mask)
    return out


def icon(app, logo, size=512):
    """Icone da loja: fundo iconBg + logo centralizada."""
    bg = app.get("iconBg") or "#FFFFFF"
    canvas = Image.new("RGB", (size, size), bg)
    if logo:
        box = int(size * 0.80)
        ratio = min(box / logo.width, box / logo.height)
        w, h = int(logo.width * ratio), int(logo.height * ratio)
        canvas.paste(logo.resize((w, h), Image.LANCZOS), ((size - w) // 2, (size - h) // 2))
    return canvas


def feature(app, logo, w=1024, h=500):
    """Grafico de destaque: fundo claro, logo a esquerda e nome a direita."""
    accent = app.get("accent") or "#3483FA"
    dark = app.get("dark") or "#0B2447"
    name = app.get("name") or ""
    tag = app.get("tagline") or ""

    img = Image.new("RGB", (w, h), "#FFFFFF")
    d = ImageDraw.Draw(img)
    d.rectangle([0, 0, w, 14], fill=accent)
    d.rectangle([0, h - 10, w, h], fill=accent)

    if logo:
        box = 300
        ratio = min(box / logo.width, box / logo.height)
        lw, lh = int(logo.width * ratio), int(logo.height * ratio)
        lg = logo.resize((lw, lh), Image.LANCZOS)
        img.paste(lg, (90 + (box - lw) // 2, (h - lh) // 2))

    x = 470
    f1 = font("segoeuib.ttf", 66)
    f2 = font("segoeui.ttf", 30)
    # quebra o nome em duas linhas se for grande
    words = name.split()
    lines, cur = [], ""
    for word in words:
        test = (cur + " " + word).strip()
        if d.textlength(test, font=f1) > w - x - 70 and cur:
            lines.append(cur)
            cur = word
        else:
            cur = test
    if cur:
        lines.append(cur)

    y = h // 2 - (len(lines) * 78 + 46) // 2
    for line in lines:
        d.text((x, y), line, font=f1, fill=dark)
        y += 78
    y += 10
    # tagline com quebra
    tw = w - x - 70
    words, cur = tag.split(), ""
    for word in words:
        test = (cur + " " + word).strip()
        if d.textlength(test, font=f2) > tw and cur:
            d.text((x, y), cur, font=f2, fill="#5A6472")
            y += 40
            cur = word
        else:
            cur = test
    if cur:
        d.text((x, y), cur, font=f2, fill="#5A6472")
    return img


def main():
    app_id = sys.argv[1] if len(sys.argv) > 1 else "suportetecnico"
    app = load_app(app_id)
    out = os.path.join(ROOT, "dist", app_id, "play")
    os.makedirs(out, exist_ok=True)
    logo = master_logo(app)

    ic = icon(app, logo, 512)
    ic.save(os.path.join(out, "icon-512.png"))

    ft = feature(app, logo)
    ft.save(os.path.join(out, "feature-1024x500.png"))

    # capa vertical para redes/WhatsApp
    v = Image.new("RGB", (1080, 1350), "#FFFFFF")
    dv = ImageDraw.Draw(v)
    dv.rectangle([0, 0, 1080, 28], fill=app.get("accent") or "#3483FA")
    if logo:
        box = 620
        ratio = min(box / logo.width, box / logo.height)
        lw, lh = int(logo.width * ratio), int(logo.height * ratio)
        v.paste(logo.resize((lw, lh), Image.LANCZOS), ((1080 - lw) // 2, 220))
    fv = font("segoeuib.ttf", 76)
    ftv = font("segoeui.ttf", 38)
    t = app.get("name") or ""
    dv.text(((1080 - dv.textlength(t, font=fv)) // 2, 900), t, font=fv, fill=app.get("dark") or "#0B2447")
    tg = app.get("tagline") or ""
    dv.text(((1080 - dv.textlength(tg, font=ftv)) // 2, 1010), tg, font=ftv, fill="#5A6472")
    v.save(os.path.join(out, "capa.png"))

    print("ok ->", out)
    for f in sorted(os.listdir(out)):
        print("  ", f)


if __name__ == "__main__":
    main()
