# Builds Rosa's MetaHuman from the free Fab MetaHuman "Hannah" (Content/Fab/MetaHuman/MHC_Hannah):
# adds hair, brows, lashes and the default outfit from the MetaHuman plugin, then assembles the
# optimized character into Content/Fab/MetaHuman/Unpacked. None of that content goes in git.
# The texture graph needs a running editor, so Tools/build_rosa.ps1 runs this as a one-off
# Content/Python/init_unreal.py, and the script quits the editor when it's done.
import unreal
state = {"n": 0, "h": None}
def run():
    L = lambda s: unreal.log("WMMH " + str(s))
    ch = unreal.load_asset("/Game/Fab/MetaHuman/MHC_Hannah.MHC_Hannah")
    L("hi-res textures %s" % ch.get_editor_property("has_high_resolution_textures") if hasattr(ch, "has_high_resolution_textures") else "")
    col = ch.internal_collection
    inst = col.default_instance
    wanted = {
        "Hair": "/MetaHumanCharacter/Optional/Grooms/Bindings/Hair/WI_Hair_M_BobMessy.WI_Hair_M_BobMessy",
        "Eyebrows": "/MetaHumanCharacter/Optional/Grooms/Bindings/Eyebrows/WI_Eyebrows_M_Natural.WI_Eyebrows_M_Natural",
        "Eyelashes": "/MetaHumanCharacter/Optional/Grooms/Bindings/Eyelashes/WI_Eyelashes_S_Fine.WI_Eyelashes_S_Fine",
        "Outfits": "/MetaHumanCharacter/Optional/Clothing/WI_DefaultGarment.WI_DefaultGarment",
    }
    keys = {}
    for slot, path in wanted.items():
        wi = unreal.load_asset(path)
        if not wi:
            L("missing " + path); continue
        try:
            k = col.try_add_item_from_wardrobe_item(slot, wi)
            keys[slot] = k
            ok = inst.try_add_slot_selection(unreal.MetaHumanPipelineSlotSelection(slot_name=slot, selected_item=k))
            L("added %s -> %s (%s)" % (slot, k, ok))
        except Exception as e:
            L("add %s failed: %s" % (slot, e))
    ss = unreal.get_editor_subsystem(unreal.MetaHumanCharacterEditorSubsystem)
    if not ss.try_add_object_to_edit(ch):
        L("cannot edit"); raise RuntimeError("edit")
    try:
        ss.assemble_for_preview(character=ch)
        def setp(slot, name, fn):
            if slot not in keys: return
            for p in inst.get_instance_parameters(item_path=unreal.MetaHumanPaletteItemPath(item_key=keys[slot])):
                L("param %s.%s" % (slot, p.name))
                if p.name == name:
                    fn(p); L("set %s.%s" % (slot, name))
        setp("Outfits", "PrimaryColorShirt", lambda p: p.set_color(value=unreal.LinearColor(0.05, 0.16, 0.12, 1)))
        setp("Outfits", "PrimaryColorPants", lambda p: p.set_color(value=unreal.LinearColor(0.12, 0.09, 0.07, 1)))
        setp("Hair", "Melanin", lambda p: p.set_float(value=0.75))
        setp("Eyebrows", "Melanin", lambda p: p.set_float(value=0.75))
        L("can build %s" % ss.can_build_meta_human(ch) if True else "")
        L("types " + str([e for e in dir(unreal.MetaHumanDefaultPipelineType) if e.isupper()]))
        L("quality " + str([e for e in dir(unreal.MetaHumanQualityLevel) if e.isupper()]))
        for t, path in [("OPTIMIZED", None), ("CINEMATIC", None), ("OPTIMIZED", "/Game/Rosa")]:
            pt = getattr(unreal.MetaHumanDefaultPipelineType, t, None)
            if pt is None:
                continue
            bp = unreal.MetaHumanCharacterEditorBuildParameters()
            bp.pipeline_type = pt
            if t == "OPTIMIZED":
                bp.pipeline_quality = unreal.MetaHumanQualityLevel.MEDIUM
            if path:
                bp.absolute_build_path = path
                bp.common_folder_path = path + "/Common"
            bp.enable_wardrobe_item_validation = False
            try:
                ss.build_meta_human(character=ch, params=bp)
                L("build ok %s %s" % (t, path))
                L("saved %s" % unreal.EditorAssetLibrary.save_directory("/Game/Fab/MetaHuman/Unpacked", only_if_is_dirty=False, recursive=True))
                break
            except Exception as e:
                L("build %s %s failed: %s" % (t, path, e))
        L("build called")
    finally:
        if ss.is_object_added_for_editing(ch):
            ss.remove_object_to_edit(ch)
    unreal.EditorAssetLibrary.save_loaded_asset(ch)
    import os
    root = unreal.Paths.project_content_dir() + "Fab/MetaHuman/Unpacked"
    for d, _, fs in os.walk(root):
        for f in fs:
            if f.startswith(("BP_", "SKM_", "SK_", "ABP")):
                L("file " + os.path.join(d, f))
def tick(dt):
    state["n"] += 1
    if state["n"] == 120:
        try:
            run()
        except Exception as e:
            unreal.log("WMMH failed " + str(e))
    if state["n"] == 1500:
        unreal.log("WMMH quitting")
        unreal.unregister_slate_post_tick_callback(state["h"])
        unreal.SystemLibrary.quit_editor()
state["h"] = unreal.register_slate_post_tick_callback(tick)
