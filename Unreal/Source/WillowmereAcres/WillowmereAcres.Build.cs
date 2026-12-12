using UnrealBuildTool;

public class WillowmereAcres : ModuleRules
{
	public WillowmereAcres(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[] {
			"Core",
			"CoreUObject",
			"Engine",
			"InputCore",
			"EnhancedInput",
			"Json", "AssetRegistry"
		});
	}
}
