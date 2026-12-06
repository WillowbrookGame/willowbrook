param([ValidateSet('Lot','Scooters')][string]$Area='Lot',[switch]$Probe,[switch]$Capture)
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){
    $project=Join-Path $HOME 'willowbrook-vehicle-art-preview'
}
$godot=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){throw 'Vehicle art preview is not installed.'}
$old=$env:APPDATA
try {
    $kind=if($Probe){'probe-'+[Guid]::NewGuid()}elseif($Capture){'capture'}else{'local'}
    $env:APPDATA=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('Willowbrook-Town-Roads-Vehicle-Art-'+$kind)
    $engine=@()
    $game=@()
    if($Area -eq 'Scooters'){$game+='--scooters'}
    if($Probe){$engine+=@('--headless','--quit-after','900');$game+='--vehicle-art-probe'}
    if($Capture){$engine+=@('--resolution','1440x900','--position','-16000,-16000');$game+='--vehicle-art-capture'}
    & $godot --path $project @engine --script res://browser-preview/open-town-vehicle-art.gd -- @game
    if($LASTEXITCODE){throw "Vehicle art preview exited with code $LASTEXITCODE"}
} finally {
    $env:APPDATA=$old
}
