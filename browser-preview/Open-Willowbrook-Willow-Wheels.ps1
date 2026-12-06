param([switch]$Probe,[switch]$Capture)
$ErrorActionPreference='Stop'
$project=Join-Path $HOME 'willowbrook-willow-wheels-preview'
$godot=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$asset=Join-Path $project 'game\vehicles\lot_art\willow-wheels-lot.glb'
if(!(Test-Path -LiteralPath $asset)){throw 'Willow Wheels asset is missing.'}
$local=[Environment]::GetFolderPath('LocalApplicationData')
$old=$env:APPDATA
try {
    $kind=if($Probe){'probe-'+[Guid]::NewGuid()}elseif($Capture){'capture'}else{'local'}
    $env:APPDATA=Join-Path $local ('Willowbrook-Willow-Wheels-'+$kind)
    $ready=$false
    if(Test-Path -LiteralPath ($asset+'.import')){
        $m=[regex]::Match([IO.File]::ReadAllText($asset+'.import'),'(?m)^path="res://(\.godot/imported/[A-Za-z0-9_.-]+\.scn)"\r?$')
        $ready=$m.Success -and (Test-Path -LiteralPath (Join-Path $project $m.Groups[1].Value))
    }
    if(!$ready){
        & $godot --headless --path $project --editor --import
        if($LASTEXITCODE){throw 'Willow Wheels asset import failed.'}
    }
    $engine=@()
    $game=@()

    if($Probe){$engine+=@('--headless','--quit-after','900');$game+='--probe'}
    if($Capture){$engine+=@('--resolution','1440x900','--position','-16000,-16000');$game+='--capture'}
    & $godot --path $project @engine --script res://browser-preview/open-willow-wheels-lot.gd -- @game
    if($LASTEXITCODE){throw "Willow Wheels preview exited with code $LASTEXITCODE"}
} finally {
    $env:APPDATA=$old
}
