# Builds Content/Wm/M_WmSky: the handheld's sky dome. The mobile renderer only shows the sky atmosphere
# through a mesh whose material is tagged as sky. "Night" is a faint glow added to it (set by WmSky.cpp);
# the sky light captures the dome, so the glow also lights the ground after dark.
# Run: UnrealEditor-Cmd <project> -run=pythonscript -script=<this file> -unattended -AllowCommandletRendering
import unreal

MEL = unreal.MaterialEditingLibrary
PATH = "/Game/Wm/M_WmSky"

if unreal.EditorAssetLibrary.does_asset_exist(PATH):
    unreal.EditorAssetLibrary.delete_asset(PATH)
mat = unreal.AssetToolsHelpers.get_asset_tools().create_asset("M_WmSky", "/Game/Wm", unreal.Material, unreal.MaterialFactoryNew())
mat.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
mat.set_editor_property("two_sided", True)
mat.set_editor_property("is_sky", True)

sky = MEL.create_material_expression(mat, unreal.MaterialExpressionSkyAtmosphereViewLuminance, -600, 0)
sun = MEL.create_material_expression(mat, unreal.MaterialExpressionSkyAtmosphereLightDiskLuminance, -600, 150)
night = MEL.create_material_expression(mat, unreal.MaterialExpressionVectorParameter, -600, 300)
night.set_editor_property("parameter_name", "Night")
night.set_editor_property("default_value", unreal.LinearColor(0, 0, 0, 1))
a = MEL.create_material_expression(mat, unreal.MaterialExpressionAdd, -350, 50)
b = MEL.create_material_expression(mat, unreal.MaterialExpressionAdd, -150, 100)
ok = [
    MEL.connect_material_expressions(sky, "", a, "A"),
    MEL.connect_material_expressions(sun, "", a, "B"),
    MEL.connect_material_expressions(a, "", b, "A"),
    MEL.connect_material_expressions(night, "", b, "B"),
    MEL.connect_material_property(b, "", unreal.MaterialProperty.MP_EMISSIVE_COLOR),
]
MEL.recompile_material(mat)
unreal.EditorAssetLibrary.save_asset(PATH)
unreal.log("WMMAT built %s %s" % (PATH, ok))
