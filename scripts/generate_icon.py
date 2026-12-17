"""Generate 1024x1024 RGB iOS AppIcon for NgọcTime without alpha channel."""

import math
from pathlib import Path
from PIL import Image, ImageDraw


def draw_app_icon(output_path: Path) -> None:
    size = 1024
    # Render at 2x supersampling for crisp anti-aliased edges, then downsample.
    scale = 2
    s = size * scale
    img = Image.new("RGB", (s, s), (12, 22, 42))
    draw = ImageDraw.Draw(img)

    # Rich dark navy-slate vertical/diagonal gradient background
    top_left = (15, 28, 56)
    bottom_right = (8, 15, 30)
    for y in range(s):
        t = y / (s - 1)
        r = int(top_left[0] * (1 - t) + bottom_right[0] * t)
        g = int(top_left[1] * (1 - t) + bottom_right[1] * t)
        b = int(top_left[2] * (1 - t) + bottom_right[2] * t)
        draw.line([(0, y), (s, y)], fill=(r, g, b))

    cx, cy = s // 2, s // 2

    # Subtle radial glow behind emblem
    glow_layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow_layer)
    for radius, alpha in [(760, 14), (620, 22), (480, 32), (340, 40)]:
        gdraw.ellipse(
            [cx - radius, cy - radius, cx + radius, cy + radius],
            fill=(255, 184, 0, alpha),
        )
    img_rgba = img.convert("RGBA")
    img_rgba = Image.alpha_composite(img_rgba, glow_layer)
    draw = ImageDraw.Draw(img_rgba)

    # Outer camera lens ring (subtle teal/cyan-slate accent)
    outer_r = int(s * 0.355)
    ring_w = int(s * 0.038)
    draw.ellipse(
        [cx - outer_r, cy - outer_r, cx + outer_r, cy + outer_r],
        outline=(44, 72, 118, 255),
        width=ring_w,
    )

    # Golden amber Timemark progress/clock arc (270 degrees + top tick)
    amber = (255, 184, 0, 255)
    amber_bright = (255, 210, 77, 255)
    arc_r = int(s * 0.355)
    draw.arc(
        [cx - arc_r, cy - arc_r, cx + arc_r, cy + arc_r],
        start=-75,
        end=215,
        fill=amber,
        width=ring_w,
    )

    # 12 clock tick marks inside bezel
    tick_outer = int(s * 0.305)
    tick_inner_major = int(s * 0.268)
    tick_inner_minor = int(s * 0.282)
    for i in range(12):
        angle = math.radians(i * 30 - 90)
        is_major = (i % 3 == 0)
        r_in = tick_inner_major if is_major else tick_inner_minor
        x1 = cx + math.cos(angle) * r_in
        y1 = cy + math.sin(angle) * r_in
        x2 = cx + math.cos(angle) * tick_outer
        y2 = cy + math.sin(angle) * tick_outer
        color = amber_bright if is_major else (130, 155, 195, 220)
        w = int(s * (0.012 if is_major else 0.007))
        draw.line([(x1, y1), (x2, y2)], fill=color, width=w)

    # Inner dark lens circle
    inner_r = int(s * 0.235)
    draw.ellipse(
        [cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r],
        fill=(18, 32, 60, 255),
        outline=(70, 105, 155, 200),
        width=int(s * 0.008),
    )

    # Location pin silhouette at center (teal-cyan) + camera/clock dot
    pin_r = int(s * 0.115)
    pin_cy = cy - int(s * 0.025)
    teal = (0, 208, 178, 255)
    # Teardrop pin polygon + circle
    tip_y = cy + int(s * 0.155)
    left_angle = math.radians(150)
    right_angle = math.radians(30)
    lx = cx + math.cos(left_angle) * pin_r
    ly = pin_cy + math.sin(left_angle) * pin_r
    rx = cx + math.cos(right_angle) * pin_r
    ry = pin_cy + math.sin(right_angle) * pin_r
    draw.polygon([(lx, ly), (cx, tip_y), (rx, ry)], fill=teal)
    draw.ellipse(
        [cx - pin_r, pin_cy - pin_r, cx + pin_r, pin_cy + pin_r],
        fill=teal,
    )

    # Inner cutout inside pin
    hole_r = int(s * 0.048)
    draw.ellipse(
        [cx - hole_r, pin_cy - hole_r, cx + hole_r, pin_cy + hole_r],
        fill=(18, 32, 60, 255),
    )

    # Clock hands radiating from pin center (10:10 iconic watch angle)
    hand_w = int(s * 0.018)
    # Hour hand (~10 o'clock)
    h_angle = math.radians(-145)
    h_len = int(s * 0.145)
    draw.line(
        [(cx, pin_cy), (cx + math.cos(h_angle) * h_len, pin_cy + math.sin(h_angle) * h_len)],
        fill=(255, 255, 255, 245),
        width=hand_w,
    )
    # Minute hand (~2 o'clock)
    m_angle = math.radians(-35)
    m_len = int(s * 0.185)
    draw.line(
        [(cx, pin_cy), (cx + math.cos(m_angle) * m_len, pin_cy + math.sin(m_angle) * m_len)],
        fill=amber_bright,
        width=int(s * 0.014),
    )

    # Center amber pivot dot
    dot_r = int(s * 0.022)
    draw.ellipse(
        [cx - dot_r, pin_cy - dot_r, cx + dot_r, pin_cy + dot_r],
        fill=amber_bright,
    )

    # Verified badge pill at bottom of emblem
    pill_w = int(s * 0.25)
    pill_h = int(s * 0.068)
    pill_y = cy + int(s * 0.265)
    draw.rounded_rectangle(
        [cx - pill_w // 2, pill_y - pill_h // 2, cx + pill_w // 2, pill_y + pill_h // 2],
        radius=pill_h // 2,
        fill=amber,
    )
    # Checkmark inside badge
    chk_pts = [
        (cx - int(s * 0.042), pill_y + int(s * 0.002)),
        (cx - int(s * 0.012), pill_y + int(s * 0.022)),
        (cx + int(s * 0.045), pill_y - int(s * 0.020)),
    ]
    draw.line(chk_pts, fill=(15, 24, 45, 255), width=int(s * 0.015), joint="curve")

    # Downsample to 1024x1024 and strip alpha (RGB only, mandatory for iOS AppIcon)
    final_rgb = img_rgba.convert("RGB").resize((size, size), Image.Resampling.LANCZOS)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    final_rgb.save(output_path, format="PNG", optimize=True)
    print(f"Generated AppIcon: {output_path} ({final_rgb.size}, mode={final_rgb.mode})")


if __name__ == "__main__":
    root = Path(__file__).resolve().parent.parent
    out = root / "NgocTime" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"
    draw_app_icon(out)
