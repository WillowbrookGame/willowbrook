param([switch]$Probe,[switch]$Capture)
$ErrorActionPreference='Stop'
$project=Split-Path -Parent $PSScriptRoot
if(!(Test-Path -LiteralPath (Join-Path $project 'project.godot'))){
    $project=Join-Path $HOME 'willowbrook-street-props-preview'
}
$godot=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$asset=Join-Path $project 'game\town_assets\street-props\cafe-bank-street-props.glb'
if(!(Test-Path -LiteralPath $asset)){throw 'Street furniture asset is missing.'}
$local=[Environment]::GetFolderPath('LocalApplicationData')
$old=$env:APPDATA
try {
    $kind=if($Probe){'probe-'+[Guid]::NewGuid()}elseif($Capture){'capture'}else{'local'}
    $env:APPDATA=Join-Path $local ('Willowbrook-Town-Roads-Street-Props-'+$kind)
    $ready=$false
    if(Test-Path -LiteralPath ($asset+'.import')){
        $m=[regex]::Match([IO.File]::ReadAllText($asset+'.import'),'(?m)^path="res://(\.godot/imported/[A-Za-z0-9_.-]+\.scn)"\r?$')
        $ready=$m.Success -and (Test-Path -LiteralPath (Join-Path $project $m.Groups[1].Value))
    }
    if(!$ready){
        & $godot --headless --path $project --editor --import
        if($LASTEXITCODE){throw 'Street furniture asset import failed.'}
    }
    $engine=@()
    $game=@()

    if($Probe){$engine+=@('--headless','--quit-after','900');$game+='--furniture-probe'}
    if($Capture){$engine+=@('--resolution','1440x900','--position','-16000,-16000');$game+='--furniture-capture'}
    & $godot --path $project @engine --script res://browser-preview/open-street-props.gd -- @game
    if($LASTEXITCODE){throw "Street furniture preview exited with code $LASTEXITCODE"}
} finally {
    $env:APPDATA=$old
}
