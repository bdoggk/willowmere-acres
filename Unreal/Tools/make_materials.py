"""Builds the game's own materials. Run headless:
UnrealEditor-Cmd.exe WillowmereAcres.uproject -run=pythonscript -script=Tools/make_materials.py

M_WmWorld: a world-aligned (box-projected) PBR surface. M_WmMoving is the same, projected from the
actor's position, for things that move (the tractor, animals, tools in the hand). Give it the base colour, normal and ORM
textures of any Megascans surface and a tile size in centimetres, and it tiles at real-world scale
on any shape: ground, walls, roofs, posts, without stretching.
"""
import unreal

MEL = unreal.MaterialEditingLibrary
AT = unreal.AssetToolsHelpers.get_asset_tools()
FOLDER = "/Game/Wm"
WAT = "/Engine/Functions/Engine_MaterialFunctions01/Texturing/WorldAlignedTexture"
WAN = "/Engine/Functions/Engine_MaterialFunctions01/Texturing/WorldAlignedNormal"


def build(NAME, moving):
    """moving: project from the actor's position, so a tractor or an animal carries its texture with it
    instead of sliding through it."""
    PATH = FOLDER + "/" + NAME
    if unreal.EditorAssetLibrary.does_asset_exist(PATH):
        unreal.EditorAssetLibrary.delete_asset(PATH)
    mat = AT.create_asset(NAME, FOLDER, unreal.Material, unreal.MaterialFactoryNew())
    mat.set_editor_property("tangent_space_normal", False)   # the world-aligned normal comes out in world space
    for usage in ("used_with_instanced_static_meshes", "used_with_nanite", "used_with_static_lighting"):
        try:
            mat.set_editor_property(usage, True)
        except Exception:
            pass

    def node(cls, x, y):
        return MEL.create_material_expression(mat, cls, x, y)

    def tex_param(name, default, sampler, x, y):
        t = node(unreal.MaterialExpressionTextureObjectParameter, x, y)
        t.set_editor_property("parameter_name", name)
        t.set_editor_property("texture", unreal.load_asset(default))
        t.set_editor_property("sampler_type", sampler)
        return t

    def func(path, x, y):
        f = node(unreal.MaterialExpressionMaterialFunctionCall, x, y)
        f.set_editor_property("material_function", unreal.load_asset(path))
        return f

    pos = None
    if moving:
        wp = node(unreal.MaterialExpressionWorldPosition, -1600, 800)
        ap = node(unreal.MaterialExpressionActorPositionWS, -1600, 900)
        pos = node(unreal.MaterialExpressionSubtract, -1400, 850)
        MEL.connect_material_expressions(wp, "", pos, "A")
        MEL.connect_material_expressions(ap, "", pos, "B")

    # tile size (cm) as a vector
    tile = node(unreal.MaterialExpressionScalarParameter, -1400, 0)
    tile.set_editor_property("parameter_name", "TileCm")
    tile.set_editor_property("default_value", 300.0)
    one = node(unreal.MaterialExpressionConstant3Vector, -1400, 120)
    one.set_editor_property("constant", unreal.LinearColor(1, 1, 1, 1))
    size = node(unreal.MaterialExpressionMultiply, -1200, 40)
    MEL.connect_material_expressions(tile, "", size, "A")
    MEL.connect_material_expressions(one, "", size, "B")

    contrast = node(unreal.MaterialExpressionConstant, -1200, 160)
    contrast.set_editor_property("r", 4.0)

    base_t = tex_param("BaseColorTexture", "/Engine/EngineMaterials/DefaultDiffuse", unreal.MaterialSamplerType.SAMPLERTYPE_COLOR, -1200, -400)
    norm_t = tex_param("NormalTexture", "/Engine/EngineMaterials/DefaultNormal", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL, -1200, 300)
    orm_t = tex_param("ORMTexture", "/Engine/EngineMaterials/DefaultDiffuse_TC_Masks", unreal.MaterialSamplerType.SAMPLERTYPE_MASKS, -1200, 600)

    base = func(WAT, -800, -400)
    MEL.connect_material_expressions(base_t, "", base, "TextureObject")
    MEL.connect_material_expressions(size, "", base, "TextureSize")
    MEL.connect_material_expressions(contrast, "", base, "ProjectionTransitionContrast")
    if pos:
        if not MEL.connect_material_expressions(pos, "", base, "WorldPosition"):
            unreal.log_warning("WMMAT could not connect WorldPosition on the base colour")

    orm = func(WAT, -800, 600)
    MEL.connect_material_expressions(orm_t, "", orm, "TextureObject")
    MEL.connect_material_expressions(size, "", orm, "TextureSize")
    MEL.connect_material_expressions(contrast, "", orm, "ProjectionTransitionContrast")
    if pos:
        MEL.connect_material_expressions(pos, "", orm, "WorldPosition")

    nrm = func(WAN, -800, 300)
    MEL.connect_material_expressions(norm_t, "", nrm, "TextureObject")
    MEL.connect_material_expressions(size, "", nrm, "TextureSize")
    MEL.connect_material_expressions(contrast, "", nrm, "ProjectionTransitionContrast")
    if pos:
        if not MEL.connect_material_expressions(pos, "", nrm, "WorldPosition"):
            unreal.log_warning("WMMAT could not connect WorldPosition on the normal")

    # colour tint
    tint = node(unreal.MaterialExpressionVectorParameter, -500, -550)
    tint.set_editor_property("parameter_name", "Tint")
    tint.set_editor_property("default_value", unreal.LinearColor(1, 1, 1, 1))
    tinted = node(unreal.MaterialExpressionMultiply, -300, -400)
    MEL.connect_material_expressions(base, "XYZ Texture", tinted, "A")
    MEL.connect_material_expressions(tint, "", tinted, "B")
    MEL.connect_material_property(tinted, "", unreal.MaterialProperty.MP_BASE_COLOR)

    MEL.connect_material_property(nrm, "XYZ Texture", unreal.MaterialProperty.MP_NORMAL)

    ao = node(unreal.MaterialExpressionComponentMask, -400, 550)
    ao.set_editor_property("r", True)
    ao.set_editor_property("g", False)
    ao.set_editor_property("b", False)
    ao.set_editor_property("a", False)
    MEL.connect_material_expressions(orm, "XYZ Texture", ao, "")
    MEL.connect_material_property(ao, "", unreal.MaterialProperty.MP_AMBIENT_OCCLUSION)

    rough = node(unreal.MaterialExpressionComponentMask, -400, 650)
    rough.set_editor_property("r", False)
    rough.set_editor_property("g", True)
    rough.set_editor_property("b", False)
    rough.set_editor_property("a", False)
    MEL.connect_material_expressions(orm, "XYZ Texture", rough, "")
    rough_mul = node(unreal.MaterialExpressionScalarParameter, -400, 760)
    rough_mul.set_editor_property("parameter_name", "RoughnessScale")
    rough_mul.set_editor_property("default_value", 1.0)
    rough_out = node(unreal.MaterialExpressionMultiply, -200, 650)
    MEL.connect_material_expressions(rough, "", rough_out, "A")
    MEL.connect_material_expressions(rough_mul, "", rough_out, "B")
    MEL.connect_material_property(rough_out, "", unreal.MaterialProperty.MP_ROUGHNESS)

    metal = node(unreal.MaterialExpressionComponentMask, -400, 860)
    metal.set_editor_property("r", False)
    metal.set_editor_property("g", False)
    metal.set_editor_property("b", True)
    metal.set_editor_property("a", False)
    MEL.connect_material_expressions(orm, "XYZ Texture", metal, "")
    MEL.connect_material_property(metal, "", unreal.MaterialProperty.MP_METALLIC)

    MEL.layout_material_expressions(mat)
    MEL.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(PATH)
    unreal.log("WMMAT built " + PATH)


def build_water():
    """M_WmWater: still pond water. Dark, glossy, with two layers of ripples drifting past each other.
    The ripple texture is a copy of one from the engine's Water plugin, kept in /Game/Wm so the game doesn't need the plugin."""
    # (copied as a file from Engine/Plugins/Experimental/Water/Content/Textures/Normals)
    dst = FOLDER + "/T_Water_TilingNormal_Waves_02"
    if not unreal.EditorAssetLibrary.does_asset_exist(dst):
        unreal.log_warning("WMMAT water normal not found in " + FOLDER)
    normal_tex = unreal.load_asset(dst) if unreal.EditorAssetLibrary.does_asset_exist(dst) else unreal.load_asset("/Engine/EngineMaterials/DefaultNormal")

    PATH = FOLDER + "/M_WmWater"
    if unreal.EditorAssetLibrary.does_asset_exist(PATH):
        unreal.EditorAssetLibrary.delete_asset(PATH)
    mat = AT.create_asset("M_WmWater", FOLDER, unreal.Material, unreal.MaterialFactoryNew())

    def node(cls, x, y):
        return MEL.create_material_expression(mat, cls, x, y)

    # world-space UVs, so the ripples are the same size however big the pond is
    wp = node(unreal.MaterialExpressionWorldPosition, -1400, 0)
    xy = node(unreal.MaterialExpressionComponentMask, -1250, 0)
    xy.set_editor_property("r", True)
    xy.set_editor_property("g", True)
    xy.set_editor_property("b", False)
    xy.set_editor_property("a", False)
    MEL.connect_material_expressions(wp, "", xy, "")

    def ripples(scale_cm, speed_x, speed_y, y):
        div = node(unreal.MaterialExpressionDivide, -1100, y)
        k = node(unreal.MaterialExpressionConstant, -1250, y + 80)
        k.set_editor_property("r", scale_cm)
        MEL.connect_material_expressions(xy, "", div, "A")
        MEL.connect_material_expressions(k, "", div, "B")
        pan = node(unreal.MaterialExpressionPanner, -950, y)
        pan.set_editor_property("speed_x", speed_x)
        pan.set_editor_property("speed_y", speed_y)
        MEL.connect_material_expressions(div, "", pan, "Coordinate")
        t = node(unreal.MaterialExpressionTextureSample, -750, y)
        t.set_editor_property("texture", normal_tex)
        t.set_editor_property("sampler_type", unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        MEL.connect_material_expressions(pan, "", t, "UVs")
        return t

    a = ripples(600.0, 0.012, 0.006, -200)
    b = ripples(1100.0, -0.007, 0.01, 150)
    blend = node(unreal.MaterialExpressionAdd, -500, 0)
    MEL.connect_material_expressions(a, "RGB", blend, "A")
    MEL.connect_material_expressions(b, "RGB", blend, "B")
    # soften: mostly flat, a little ripple
    flat = node(unreal.MaterialExpressionConstant3Vector, -500, 150)
    flat.set_editor_property("constant", unreal.LinearColor(0, 0, 1, 1))
    soft = node(unreal.MaterialExpressionLinearInterpolate, -300, 50)
    amt = node(unreal.MaterialExpressionConstant, -500, 250)
    amt.set_editor_property("r", 0.12)
    MEL.connect_material_expressions(flat, "", soft, "A")
    MEL.connect_material_expressions(blend, "", soft, "B")
    MEL.connect_material_expressions(amt, "", soft, "Alpha")
    norm = node(unreal.MaterialExpressionNormalize, -150, 50)
    MEL.connect_material_expressions(soft, "", norm, "")
    MEL.connect_material_property(norm, "", unreal.MaterialProperty.MP_NORMAL)

    col = node(unreal.MaterialExpressionConstant3Vector, -300, -300)
    col.set_editor_property("constant", unreal.LinearColor(0.012, 0.03, 0.028, 1))
    MEL.connect_material_property(col, "", unreal.MaterialProperty.MP_BASE_COLOR)
    rough = node(unreal.MaterialExpressionConstant, -300, 300)
    rough.set_editor_property("r", 0.03)
    MEL.connect_material_property(rough, "", unreal.MaterialProperty.MP_ROUGHNESS)
    spec = node(unreal.MaterialExpressionConstant, -300, 380)
    spec.set_editor_property("r", 0.6)
    MEL.connect_material_property(spec, "", unreal.MaterialProperty.MP_SPECULAR)

    MEL.layout_material_expressions(mat)
    MEL.recompile_material(mat)
    unreal.EditorAssetLibrary.save_asset(PATH)
    unreal.log("WMMAT built " + PATH)


build("M_WmWorld", False)
build("M_WmMoving", True)
build_water()


# ---- Downloaded Fab / Megascans content: the game draws plants and trees as instanced meshes, which
# their master materials don't allow out of the box (the engine would swap in its grey default).
def base_material(m):
    seen = 0
    while isinstance(m, unreal.MaterialInstance) and seen < 16:
        m = m.get_editor_property("parent")
        seen += 1
    return m if isinstance(m, unreal.Material) else None


registry = unreal.AssetRegistryHelpers.get_asset_registry()
bases = {}
instances = []
for root in ("/Game/Fab", "/Game/EuropeanHornbeam", "/Game/BlackAlder"):
    for data in registry.get_assets_by_path(root, recursive=True):
        cls = str(data.asset_class_path.asset_name)
        if cls not in ("Material", "MaterialInstanceConstant"):
            continue
        asset = data.get_asset()
        if cls == "MaterialInstanceConstant":
            instances.append(asset)
        b = base_material(asset)
        if b:
            bases[b.get_path_name()] = b

fixed = 0
for path, b in bases.items():
    if not b.get_editor_property("used_with_instanced_static_meshes"):
        b.set_editor_property("used_with_instanced_static_meshes", True)
        MEL.recompile_material(b)
        unreal.EditorAssetLibrary.save_loaded_asset(b, False)
        fixed += 1
for mi in instances:
    unreal.EditorAssetLibrary.save_loaded_asset(mi, False)
unreal.log("WMMAT instancing switched on for %d of %d master materials, %d instances resaved" % (fixed, len(bases), len(instances)))
