# Package Willowmere Acres for Android (the AYN Thor): arm64, Vulkan, ASTC textures.
# Needs the Android SDK and NDK r27c (ANDROID_HOME, NDKROOT and JAVA_HOME set). The first cook takes a long time.
# Output: Build\Android_ASTC in the repo, with an Install_*.bat to put it on a device over USB (adb).
# Shipping is the default: Development builds sometimes crash at startup in Unreal's memory tracker.
# Use -Config Development for logs and console commands. Close the game and editor first, or the build refuses to run.
param([ValidateSet("Shipping", "Development")][string]$Config = "Shipping")
$Proj = Split-Path $PSScriptRoot -Parent
$Repo = Split-Path $Proj -Parent
$UAT = "C:\Program Files\Epic Games\UE_5.9\Engine\Build\BatchFiles\RunUAT.bat"

# Gradle runs gradlew.bat from its own folder, which this setting (on in some shells) forbids
Remove-Item Env:NoDefaultCurrentDirectoryInExePath -ErrorAction SilentlyContinue

# the shared game data goes in the package as loose files (see DirectoriesToAlwaysStageAsNonUFS)
New-Item -ItemType Directory -Force "$Proj\Content\Data" | Out-Null
Copy-Item "$Repo\data\*.json" "$Proj\Content\Data\" -Force

& $UAT BuildCookRun "-project=$Proj\WillowmereAcres.uproject" -platform=Android -cookflavor=ASTC `
    "-clientconfig=$Config" -build -cook -stage -pak -package -archive "-archivedirectory=$Repo\Build" `
    -utf8output -nop4 -unattended
exit $LASTEXITCODE
