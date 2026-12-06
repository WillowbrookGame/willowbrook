param([ValidateSet('Ferry','Skate')][string]$Area='Ferry',[switch]$Probe,[switch]$Capture)
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){
    $project=Join-Path $HOME 'willowbrook-waterfront-preview'
}
$godot=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){throw 'Waterfront preview is not installed.'}
$old=$env:APPDATA
try {
    $kind=if($Probe){'probe-'+[Guid]::NewGuid()}elseif($Capture){'capture'}else{'local'}
    $env:APPDATA=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) ('Willowbrook-Town-Roads-Waterfront-'+$kind)
    $engine=@()
    $game=@()
    if($Area -eq 'Skate'){$game+='--start-skate'}
    if($Probe){$engine+=@('--headless','--fixed-fps','60','--quit-after','1200');$game+='--waterfront-probe'}
    if($Capture){$engine+=@('--resolution','1440x900','--position','-16000,-16000');$game+='--waterfront-capture'}
    & $godot --path $project @engine --script res://browser-preview/open-town-waterfront.gd -- @game
    if($LASTEXITCODE){throw "Waterfront preview exited with code $LASTEXITCODE"}
} finally {
    $env:APPDATA=$old
}
