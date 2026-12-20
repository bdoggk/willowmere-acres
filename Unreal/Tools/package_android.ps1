# Package Willowmere Acres for Android (the AYN Thor): arm64, Vulkan, ASTC textures.
# Needs the Android SDK and NDK r27c (ANDROID_HOME, NDKROOT and JAVA_HOME set). The first cook takes a long time.
# Output: Build\Android_ASTC in the repo, with Install_WillowmereAcres-arm64.bat to put it on a device over USB (adb).
$Proj = Split-Path $PSScriptRoot -Parent
$Repo = Split-Path $Proj -Parent
$UAT = "C:\Program Files\Epic Games\UE_5.9\Engine\Build\BatchFiles\RunUAT.bat"

# the shared game data goes in the package as loose files (see DirectoriesToAlwaysStageAsNonUFS)
New-Item -ItemType Directory -Force "$Proj\Content\Data" | Out-Null
Copy-Item "$Repo\data\*.json" "$Proj\Content\Data\" -Force

& $UAT BuildCookRun "-project=$Proj\WillowmereAcres.uproject" -platform=Android -cookflavor=ASTC `
    -clientconfig=Development -build -cook -stage -pak -package -archive "-archivedirectory=$Repo\Build" `
    -utf8output -nop4 -unattended
exit $LASTEXITCODE
