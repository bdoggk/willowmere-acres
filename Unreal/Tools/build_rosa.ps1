# Build Rosa's MetaHuman (see build_rosa.py). Close the editor first; takes a few minutes.
$Proj = Split-Path $PSScriptRoot -Parent
$Editor = "C:\Program Files\Epic Games\UE_5.9\Engine\Binaries\Win64\UnrealEditor.exe"
New-Item -ItemType Directory -Force "$Proj\Content\Python" | Out-Null
Copy-Item "$PSScriptRoot\build_rosa.py" "$Proj\Content\Python\init_unreal.py"
try {
    $p = Start-Process $Editor -ArgumentList "`"$Proj\WillowmereAcres.uproject`" -nosplash -log" -PassThru
    $p.WaitForExit()
} finally {
    Remove-Item "$Proj\Content\Python\init_unreal.py" -ErrorAction SilentlyContinue
}
Select-String -Path "$Proj\Saved\Logs\WillowmereAcres.log" -Pattern "WMMH (build|saved|failed)" | ForEach-Object { $_.Line }
