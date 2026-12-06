param([ValidateSet('Arrival','Town','Dive','Snack','Charter','Pier','Rod')][string]$Area='Arrival',[switch]$Probe,[switch]$Capture)
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){
    $project=Join-Path $HOME 'willowbrook-beach-facelift-preview'
}
$godot=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){throw 'Beach facelift preview is not installed.'}
$old=$env:APPDATA
try {
    $kind=if($Probe){'probe-'+[Guid]::NewGuid()}elseif($Capture){'capture'}else{'local'}
    $env:APPDATA=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('Willowbrook-Beach-Facelift-'+$kind)
    $engine=@()
    $game=@()
    if($Area -eq 'Town' -and !$Probe -and !$Capture){$game+='--beach-town'}
    if($Area -eq 'Dive'){$game+='--beach-dive'}
    if($Area -eq 'Snack'){$game+='--beach-snack'}
    if($Area -eq 'Charter'){$game+='--beach-charter'}
    if($Area -eq 'Pier'){$game+='--beach-pier'}
    if($Area -eq 'Rod'){$game+='--beach-rod'}
    if($Probe){$engine+=@('--headless','--fixed-fps','60','--quit-after','1200');$game+='--beach-probe'}
    if($Capture){$engine+=@('--resolution','1440x900','--position','-16000,-16000');$game+='--beach-capture'}
    & $godot --path $project @engine --script res://browser-preview/open-beach-facelift.gd -- @game
    if($LASTEXITCODE){throw "Beach facelift preview exited with code $LASTEXITCODE"}
} finally {$env:APPDATA=$old}
