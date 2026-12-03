extends "res://__smoke/smoke_base.gd"
## Windowed GLES3 coverage probe, rig/portrait benchmarks and Stage 5 review sheets.

const PROBE_BOUNDS: Rect2i = Rect2i(0, 0, 192, 192)
const BENCH_PORTRAITS: int = 40
const NIGHT_TOP: Color = Color("#140d29")
const NIGHT_BOTTOM: Color = Color("#302249")
const DAY_TOP: Color = Color("#eef3ff")
const DAY_BOTTOM: Color = Color("#d0ddf2")

var _out_dir: String = ""
var _sheet: Control


func _ready() -> void:
    await frames(2)
    for arg: String in OS.get_cmdline_user_args():
        if arg.begins_with("--shots="):
            _out_dir = arg.substr(8)
    # Opt in for the driver's unsupported-MSAA warning; routine shot runs stay clean.
    var probe_msaa: bool = "--probe-msaa" in OS.get_cmdline_user_args()
    var old_cap: int = Engine.max_fps
    var old_vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
    var old_msaa: Viewport.MSAA = get_viewport().msaa_2d
    Engine.max_fps = 0
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    var gpu: String = RenderingServer.get_video_adapter_name()
    print("SMOKE info: GPU ", gpu, " root ", get_tree().root.size)
    await _probe_aa(probe_msaa)
    await _benchmark_rigs(probe_msaa)
    get_viewport().msaa_2d = old_msaa
    await _benchmark_portraits()
    if not _out_dir.is_empty():
        await _review_sheets()
    DisplayServer.window_set_vsync_mode(old_vsync)
    Engine.max_fps = old_cap
    finish()


func _probe_aa(probe_msaa: bool) -> void:
    var root_probe: Node2D = _make_probe()
    add_child(root_probe)
    var bake := SubViewport.new()
    bake.size = PROBE_BOUNDS.size
    bake.disable_3d = true
    bake.transparent_bg = true
    add_child(bake)
    bake.add_child(_make_probe())
    var modes: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED]
    if probe_msaa:
        modes.append(Viewport.MSAA_4X)
    for aa: Viewport.MSAA in modes:
        get_viewport().msaa_2d = aa
        bake.msaa_2d = aa
        bake.render_target_update_mode = SubViewport.UPDATE_ONCE
        await frames(3)
        await RenderingServer.frame_post_draw
        var main_img: Image = get_viewport().get_texture().get_image()
        var sub_img: Image = bake.get_texture().get_image()
        var main_counts: Vector3i = _coverage(main_img)
        var sub_counts: Vector3i = _coverage(sub_img)
        print("SMOKE info: 2D AA %s counts (zero, intermediate, full) root=%s sub=%s" % [
            "off" if aa == Viewport.MSAA_DISABLED else "4x", main_counts, sub_counts,
        ])
        check(main_counts.x > 0 and main_counts.z > 0, "root polygon and background both visible")
        check(sub_counts.x > 0 and sub_counts.z > 0, "bake polygon and background both visible")
    root_probe.queue_free()
    bake.queue_free()
    await frames(2)


func _make_probe() -> Node2D:
    var node := Node2D.new()
    var poly := Polygon2D.new()
    poly.color = Color.WHITE
    poly.antialiased = false
    poly.polygon = PackedVector2Array([
        Vector2(21.25, 31.5), Vector2(171.75, 54.25),
        Vector2(142.5, 169.75), Vector2(38.75, 148.25),
    ])
    var back := ColorRect.new()
    back.size = Vector2(PROBE_BOUNDS.size)
    back.color = Color.BLACK
    node.add_child(back)
    node.add_child(poly)
    return node


func _coverage(img: Image) -> Vector3i:
    var counts := Vector3i.ZERO
    if img == null or not Rect2i(Vector2i.ZERO, img.get_size()).encloses(PROBE_BOUNDS):
        return counts
    for y: int in range(PROBE_BOUNDS.size.y):
        for x: int in range(PROBE_BOUNDS.size.x):
            var value: float = img.get_pixel(x, y).r
            if value <= 0.0:
                counts.x += 1
            elif value >= 1.0:
                counts.z += 1
            else:
                counts.y += 1
    return counts


func _benchmark_rigs(probe_msaa: bool) -> void:
    var world := Node2D.new()
    add_child(world)
    var pets: Array[Dictionary] = [
        GameData.make_founder_instance(GameData.FOUNDERS[0]),
        GameData.make_founder_instance(GameData.FOUNDERS[2]),
        _hybrid(101, 0, 2, 2, 2, ["claws"]),
        _hybrid(103, 1, 4, 3, 3, ["wings_bat", "tentacles"]),
        _hybrid(105, 4, 9, 4, 4),
        GameData.make_supreme_demo("8_9_4"),
    ]
    for i: int in pets.size():
        var rig := TubbyRig.new()
        world.add_child(rig)
        var col: int = i % 3
        var row: int = 0 if i < 3 else 1
        rig.position = Vector2(225 + col * 410, 220 + row * 350)
        rig.setup(pets[i], 1.06, 1.0 if row == 0 else -1.0)
        rig.t = 0.5 + float(i) * 0.35
    var modes: Array[Viewport.MSAA] = [
        Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED,
    ]
    if probe_msaa:
        modes[1] = Viewport.MSAA_4X
    for aa: Viewport.MSAA in modes:
        get_viewport().msaa_2d = aa
        await frames(45)
        var sample: Vector4 = await _sample_frames()
        var mode: String = "off" if aa == Viewport.MSAA_DISABLED else "4x"
        print(
            "SMOKE info: 6 rigs %s wall mean=%.3f p50=%.3f p95=%.3f ms; TIME_PROCESS peak=%.3f ms"
            % [mode, sample.x, sample.y, sample.z, sample.w]
        )
    world.queue_free()
    await frames(2)


func _sample_frames() -> Vector4:
    var times := PackedFloat64Array()
    var start: int = Time.get_ticks_usec()
    var last: int = start
    var process_peak: float = 0.0
    while times.size() < 160 or last - start < 1300000:
        await get_tree().process_frame
        var now: int = Time.get_ticks_usec()
        times.append(float(now - last) / 1000.0)
        last = now
        var process_ms: float = Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
        process_peak = maxf(process_peak, process_ms)
    times.sort()
    return Vector4(
        float(last - start) / float(times.size()) / 1000.0,
        times[floori(times.size() * 0.50)], times[floori(times.size() * 0.95)], process_peak,
    )


func _benchmark_portraits() -> void:
    var old_3d: bool = Settings.graphics_3d
    Settings.graphics_3d = false
    for pass_idx: int in range(3):
        Portraits.clear()
        Portraits.reset_stats()
        var t_start: int = Time.get_ticks_usec()
        for i: int in range(BENCH_PORTRAITS):
            var tier: int = 1 + i % 4
            var muts: Array = ["wings_bat", "tentacles"] if i % 3 == 0 else []
            var p: Dictionary = _hybrid(500 + i, i % 8, 8 + (i % 2), tier, tier, muts)
            Portraits.get_portrait(p, 128 if i % 2 == 0 else 96)
        for _i: int in range(BENCH_PORTRAITS * 4 + 20):
            if Portraits.pending_count() == 0:
                break
            await get_tree().process_frame
        var wall_ms: float = float(Time.get_ticks_usec() - t_start) / 1000.0 / BENCH_PORTRAITS
        check(Portraits.bake_count() == BENCH_PORTRAITS, "40 2D portrait bakes, pass %d" % pass_idx)
        var metrics: Array[float] = [
            wall_ms, Portraits.avg_bake_ms(), Portraits.avg_setup_ms(), Portraits.avg_readback_ms(),
        ]
        print(
            "SMOKE info: portrait 96/128px wall=%.3f ms; bake=%.3f setup=%.3f read=%.3f" % metrics
        )
    Portraits.clear()
    Settings.graphics_3d = old_3d


func _hybrid(uid: int, lo: int, hi: int, tier: int, rar: int, muts: Array = []) -> Dictionary:
    var cfg: Dictionary = {"tier": tier, "v": 0, "rar": rar, "lvl": 1, "genes": {}, "muts": muts}
    var pet: Dictionary = GameData._build_hybrid(uid, lo, hi, cfg)
    pet["ant"] = ["triangle", "circle", "curly", "cross"][tier - 1]
    pet["tv"] = ["classic", "heart", "galaxy", "aurora"][tier - 1]
    pet["hat"] = false
    pet["pat"] = 0
    return pet


func _review_sheets() -> void:
    UiWindow.set_override(false, 1.0)
    var founders: Array[Dictionary] = []
    for f: Dictionary in GameData.FOUNDERS:
        founders.append(GameData.make_founder_instance(f))
    var hybrids: Array[Dictionary] = [
        _hybrid(102, 0, 2, 1, 1),
        _hybrid(103, 0, 2, 2, 2, ["claws"]),
        _hybrid(106, 1, 5, 3, 3),
        _hybrid(107, 2, 8, 3, 3),
        _hybrid(109, 4, 8, 3, 3, ["wings_bat", "tentacles"]),
        _hybrid(111, 1, 9, 4, 3, ["tentacles", "crystal_spikes"]),
        _hybrid(113, 0, 7, 2, 4),
        GameData.make_supreme_demo("8_9_4"),
    ]
    var captions: Array[String] = [
        "I · Пламя и флора", "II · Когти", "III · Крылья", "III · Плащ",
        "III · Крылья и щупальца", "IV · Корона и кольцо", "II · Легендарный", "Высшая легенда",
    ]
    for night: bool in [true, false]:
        var suffix: String = "night" if night else "day"
        await _make_sheet(night, "Созвездие основателей", "Первые десять телепузиков")
        await _grid(founders, [], 5, "stage5_rig_founders_" + suffix)
        await _make_sheet(night, "Гибриды и легенды", "От первой ступени до Высшей легенды")
        await _grid(hybrids, captions, 4, "stage5_rig_tiers_" + suffix)
    await _portrait_sizes()
    await _edge_sheet()


func _make_sheet(night: bool, title: String, subtitle: String) -> void:
    if is_instance_valid(_sheet):
        _sheet.free()
    await frames(1)
    _sheet = Control.new()
    add_child(_sheet)
    var view_size: Vector2 = get_viewport().get_visible_rect().size
    _sheet.size = view_size
    _sheet.theme = UiWindow.get_theme_for_mode(night)
    var ramp := Gradient.new()
    ramp.colors = PackedColorArray([NIGHT_TOP, NIGHT_BOTTOM] if night else [DAY_TOP, DAY_BOTTOM])
    var gradient := GradientTexture2D.new()
    gradient.gradient = ramp
    gradient.fill_to = Vector2(0.3, 1.0)
    _texture(_sheet, gradient, Rect2(Vector2.ZERO, view_size))

    var rng := RandomNumberGenerator.new()
    rng.seed = 36025
    for i: int in 44:
        var point := Vector2(
            rng.randf_range(12, view_size.x - 12), rng.randf_range(8, view_size.y - 8),
        )
        var star := ColorRect.new()
        star.position = point.round()
        star.size = Vector2.ONE * (2.0 if i % 9 == 0 else 1.0)
        star.color = Color(0.79, 0.71, 0.99, 0.58) if night else Color(0.31, 0.43, 0.72, 0.38)
        _sheet.add_child(star)

    _label(_sheet, title, &"TitleLabel", Rect2(32, 19, view_size.x - 64, 32), false)
    _label(_sheet, subtitle, &"DimLabel", Rect2(33, 56, view_size.x - 66, 25), false)


func _grid(pets: Array[Dictionary], captions: Array[String], cols: int, file: String) -> void:
    var card_w: float = floorf((_sheet.size.x - 64.0 - (cols - 1) * 16.0) / cols)
    var card_h: float = floorf((_sheet.size.y - 130.0) * 0.5)
    for i: int in pets.size():
        var pet: Dictionary = pets[i]
        var pos := Vector2(32 + (i % cols) * (card_w + 16), 96 + (card_h + 13) * int(i >= cols))
        var card: Panel = _card(Rect2(pos, Vector2(card_w, card_h)), int(pet["rar"]))
        _badge(card, int(pet["e1"]), Vector2(15, 15))
        if int(pet["e2"]) >= 0 and int(pet["e2"]) != int(pet["e1"]):
            _badge(card, int(pet["e2"]), Vector2(41, 15))
        _place_rig(card, pet, Vector2(card_w * 0.5, card_h * 0.47), 1.22, 0.55)
        var caption: String = str(pet["name"]) if captions.is_empty() else captions[i]
        _label(card, caption, &"SubtitleLabel", Rect2(8, card_h - 45, card_w - 16, 29))
    await _save_sheet(file)


func _portrait_sizes() -> void:
    var pet: Dictionary = _hybrid(143, 0, 2, 4, 4)
    await _make_sheet(true, "Один герой, два портрета", "Маленький и большой")
    var old_3d: bool = Settings.graphics_3d
    Settings.graphics_3d = false
    var small: Texture2D = await _portrait(pet, 96)
    var full: Texture2D = await _portrait(pet, 256)
    check(small != null and full != null, "96px and 256px use the portrait baker")
    var width: float = 340.0
    for i: int in 2:
        var card: Panel = _card(Rect2(_sheet.size.x * 0.5 + (i - 1) * 370 + 15, 118, width, 530), 4)
        var sz: float = 96.0 if i == 0 else 256.0
        _badge(card, 0, Vector2(18, 17))
        _badge(card, 2, Vector2(45, 17))
        _texture(card, small if i == 0 else full, Rect2((width - sz) * 0.5, 255 - sz * 0.5, sz, sz))
        var size_label: String = "Маленький · 96" if i == 0 else "Большой · 256"
        _label(card, size_label, &"SubtitleLabel", Rect2(0, 420, width, 35))
        var caption: String = "Корона" if i == 0 else "Корона, плащ и кольцо"
        _label(card, caption, &"DimLabel", Rect2(0, 455, width, 30))
    await _save_sheet("stage5_rig_portrait_sizes")
    Portraits.clear()
    Settings.graphics_3d = old_3d


func _portrait(pet: Dictionary, px: int) -> Texture2D:
    for i: int in 35:
        var tex: Texture2D = Portraits.get_portrait(pet, px)
        if tex != null:
            return tex
        await get_tree().process_frame
    return null


func _edge_sheet() -> void:
    var crops: Array[Image] = []
    var pet: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[0])
    for i: int in 3:
        UiWindow.set_override(i == 2, 1.5 if i == 2 else 1.0)
        await _make_sheet(false, "Контур", "")
        var center := (_sheet.size * 0.5).round()
        var rig: TubbyRig = _place_rig(_sheet, pet, center, 1.0 if i == 0 else 0.5, 0.58)
        await frames(2)
        await RenderingServer.frame_post_draw
        var src: Image = get_viewport().get_texture().get_image()
        var window_xf: Transform2D = get_viewport().get_final_transform()
        var xf: Transform2D = window_xf * rig.get_global_transform_with_canvas()
        var pixel: Vector2 = xf * Vector2(-45, -36)
        var crop: Rect2i = Rect2i(Vector2i(pixel.round()) - Vector2i(19, 19), Vector2i(38, 38))
        var edge: Image = src.get_region(crop)
        check(_edge_has_continuous_fill(edge), "no gaps between fill and outline, mode %d" % i)
        edge.resize(266, 266, Image.INTERPOLATE_NEAREST)
        crops.append(edge)
    UiWindow.set_override(false, 1.0)
    await _make_sheet(false, "Чистый контур", "Один и тот же край в трёх масштабах")
    var w: float = floorf((_sheet.size.x - 96) / 3.0)
    var names: Array[String] = ["Обычный · 1×", "Маленький · 0,5×", "Компактный · 1,5×"]
    for i: int in 3:
        var card: Panel = _card(Rect2(32 + i * (w + 16), 118, w, 550), 1)
        var crop_tex: Texture2D = ImageTexture.create_from_image(crops[i])
        _texture(card, crop_tex, Rect2((w - 266) * 0.5, 210, 266, 266), true)
        _place_rig(card, pet, Vector2(w * 0.5, 106), 0.8, 0.58)
        _label(card, names[i], &"SubtitleLabel", Rect2(0, 496, w, 32))
    await _save_sheet("stage5_rig_edges")
    UiWindow.clear_override()


func _edge_has_continuous_fill(crop: Image) -> bool:
    var covered_rows: int = 0
    for y: int in crop.get_height():
        var saw_ink: bool = false
        var saw_gap: bool = false
        for x: int in crop.get_width():
            var col: Color = crop.get_pixel(x, y)
            if col.r < 0.42 and col.g < 0.36 and col.b < 0.50:
                saw_ink = true
                saw_gap = false
            elif saw_ink and col.r > 0.7 and col.g < 0.38 and col.b < 0.48:
                if saw_gap:
                    return false
                covered_rows += 1
                break
            elif saw_ink and col.b > 0.78 and col.g > 0.74:
                saw_gap = true
    return covered_rows >= 6


func _place_rig(parent: Node, p: Dictionary, at: Vector2, zoom: float, time: float) -> TubbyRig:
    var rig := TubbyRig.new()
    parent.add_child(rig)
    rig.position = at
    rig.setup(p, zoom)
    rig.t = time
    rig.set_idle_paused(true)
    rig.set_process(false)
    return rig


func _badge(parent: Node, e: int, at: Vector2) -> void:
    _texture(parent, UiIcons.element(e), Rect2(at, Vector2(20, 20)))


func _card(rect: Rect2, rarity: int) -> Panel:
    var panel := Panel.new()
    # Use the same panel style as the matching inventory card.
    var style_id := StringName("CardPanelR%d" % clampi(rarity, 1, 5))
    panel.theme_type_variation = style_id
    panel.position = rect.position
    panel.size = rect.size
    _sheet.add_child(panel)
    return panel


func _texture(parent: Node, tex: Texture2D, rect: Rect2, pixel: bool = false) -> void:
    var item := TextureRect.new()
    item.texture = tex
    item.position = rect.position
    item.size = rect.size
    item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    if pixel:
        item.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
    parent.add_child(item)


func _label(parent: Node, text: String, kind: StringName, rect: Rect2, center: bool = true) -> void:
    var label := Label.new()
    label.theme_type_variation = kind
    label.text = text
    label.position = rect.position
    label.size = rect.size
    if center:
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    parent.add_child(label)


func _save_sheet(stem: String) -> void:
    await frames(2)
    await RenderingServer.frame_post_draw
    var image: Image = get_viewport().get_texture().get_image()
    check(image.save_png(_out_dir.path_join(stem + ".png")) == OK, "shot " + stem)
