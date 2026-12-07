param([switch]$Capture)
$ErrorActionPreference='Stop'
$project=Join-Path $HOME 'willowbrook-store-interior-preview'
$engine=Join-Path $HOME 'OneDrive\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
$old=$env:APPDATA
try {
  $kind=if($Capture){'capture'}else{'local'}
  $env:APPDATA=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "Willowbrook-Store-Interior-$kind"
  $engineArgs=@()
  $previewArgs=@()
  if($Capture){$engineArgs+=@('--resolution','1440x900','--position','-16000,-16000');$previewArgs+='--store-capture'}
  & $engine --path $project @engineArgs --script res://browser-preview/open-store-interior.gd -- @previewArgs
  if($LASTEXITCODE){throw "Store preview exited with code $LASTEXITCODE"}
} finally {$env:APPDATA=$old}
