import build123d as bd
import koicad_sdk as kc

WIDTH = kc.param("width", 760.0, min=660.0, max=900.0, unit="mm", desc="Chest width")
DEPTH = kc.param("depth", 440.0, min=380.0, max=520.0, unit="mm", desc="Chest depth")
HEIGHT = kc.param("height", 920.0, min=820.0, max=1040.0, unit="mm", desc="Chest total height")


def _make_drawer(w: float, d: float, h: float) -> bd.Shape:
    outer = bd.Pos(0, 0, h / 2.0) * bd.Box(w, d, h)
    cavity = bd.Pos(0, 0, 13.0 + (h - 12.0) / 2.0) * bd.Box(w - 28.0, d - 28.0, h - 10.0)
    front_plate = bd.Pos(0, -d / 2.0 - 9.0, h / 2.0) * bd.Box(w + 18.0, 18.0, h)
    return (outer - cavity) + front_plate


def _make_pull(span: float = 150.0) -> bd.Shape:
    bar = bd.Pos(0, -22.0, 0) * bd.Box(span, 10.0, 12.0)
    post_l = bd.Pos(-span / 2.0 + 12.0, -11.0, 0) * bd.Box(12.0, 22.0, 12.0)
    post_r = bd.Pos(span / 2.0 - 12.0, -11.0, 0) * bd.Box(12.0, 22.0, 12.0)
    return bar + post_l + post_r


@kc.model(name="antique_chest", domain="furniture")
def build():
    asm = kc.Assembly("antique_chest")

    foot_h = 80.0
    top_t = 32.0
    side_t = 30.0
    plinth_t = 24.0
    div_t = 20.0
    # Leave an 85mm deep rear compartment behind the top 2 drawers!
    rear_wall_t = 20.0
    secret_d = 75.0
    inner_back_t = 20.0
    front_bay_d = DEPTH - rear_wall_t - secret_d - inner_back_t

    # Four sturdy block feet resting at Z = 0
    fx = WIDTH / 2.0 - 65.0
    fy = DEPTH / 2.0 - 60.0
    for fname, x, y in [
        ("foot_fl", -fx, -fy),
        ("foot_fr", fx, -fy),
        ("foot_bl", -fx, fy),
        ("foot_br", fx, fy),
    ]:
        foot = bd.Pos(x, y, foot_h / 2.0) * bd.Cone(24.0, 32.0, foot_h)
        asm.add_part(foot, name=fname, material="walnut_wood")

    body_h = HEIGHT - foot_h - top_t
    shell_outer = bd.Pos(0, 0, foot_h + body_h / 2.0) * bd.Box(WIDTH, DEPTH, body_h)
    top_cornice = bd.Pos(0, 0, HEIGHT - top_t / 2.0) * bd.Box(WIDTH + 36.0, DEPTH + 28.0, top_t)
    shell = shell_outer + top_cornice

    bay_w = WIDTH - side_t * 2.0
    bay_h = (body_h - plinth_t - div_t * 3.0 - 16.0) / 4.0
    bay_y = -DEPTH / 2.0 + front_bay_d / 2.0 - 2.0

    # Cut 4 front drawer bays
    drawer_zs = []
    for i in range(4):
        z0 = foot_h + plinth_t + i * (bay_h + div_t)
        drawer_zs.append(z0)
        cut = bd.Pos(0, bay_y, z0 + bay_h / 2.0) * bd.Box(bay_w, front_bay_d + 4.0, bay_h)
        shell = shell - cut

    # Cut rear hidden compartment behind upper half (accessible by prying back_panel_loose)
    secret_w = WIDTH - 140.0
    secret_z0 = drawer_zs[2]
    secret_h = (drawer_zs[3] + bay_h) - secret_z0
    secret_y_center = DEPTH / 2.0 - (secret_d + rear_wall_t) / 2.0 + 2.0
    secret_cut = bd.Pos(0, secret_y_center, secret_z0 + secret_h / 2.0) * bd.Box(
        secret_w, secret_d + rear_wall_t + 4.0, secret_h
    )
    shell = shell - secret_cut
    asm.add_part(shell, name="cabinet_shell", material="walnut_wood")

    # 4 drawers + 4 brass pulls
    drw_w = bay_w - 4.0
    drw_d = front_bay_d - 8.0
    drw_h = bay_h - 4.0
    drw_y = -DEPTH / 2.0 + drw_d / 2.0
    front_face_y = drw_y - drw_d / 2.0 - 18.0

    for idx, z0 in enumerate(drawer_zs, start=1):
        drw = bd.Pos(0, drw_y, z0) * _make_drawer(drw_w, drw_d, drw_h)
        asm.add_part(drw, name=f"drawer_{idx}", material="oak_wood")
        pull = bd.Pos(0, front_face_y, z0 + drw_h / 2.0) * _make_pull(156.0)
        asm.add_part(pull, name=f"handle_{idx}", material="brass_brushed")

    # Pryable loose back panel covering the rear hidden compartment (flush on +Y = DEPTH/2)
    panel_t = 14.0
    back_panel_loose = bd.Pos(0, DEPTH / 2.0 + panel_t / 2.0, secret_z0 + secret_h / 2.0) * bd.Box(
        secret_w + 24.0, panel_t, secret_h + 24.0
    )
    asm.add_part(back_panel_loose, name="back_panel_loose", material="oak_wood")

    # Hidden gold ingot resting cleanly on the secret compartment shelf (Z = secret_z0)
    bar_w, bar_d, bar_h = 150.0, 52.0, 36.0
    bar_y = DEPTH / 2.0 - rear_wall_t - secret_d / 2.0
    hidden_gold_bar = bd.Pos(0, bar_y, secret_z0 + bar_h / 2.0) * bd.Box(bar_w, bar_d, bar_h)
    asm.add_part(hidden_gold_bar, name="hidden_gold_bar", material="brass_brushed")

    return asm
