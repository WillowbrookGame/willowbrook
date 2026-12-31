param(
 [Parameter(Mandatory=$true)][string] $Godot,
 [Parameter(Mandatory=$true)][string] $Out,
 [string] $ExperimentalShaderTemplate,
 [switch] $SkyhillPark,
 [switch] $Classic
)
$ErrorActionPreference='Stop'
$project=(Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$exe=(Resolve-Path -LiteralPath $Godot).Path
$output=[IO.Path]::GetFullPath($Out)
if($output -eq $project -or $output.StartsWith($project+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Export to a directory outside the canonical project.'}
$stage=Join-Path ([IO.Path]::GetTempPath()) ('willowbrook-export-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage|Out-Null
foreach($node in @('project.godot','export_presets.cfg','LICENSE','LICENSING.md','THIRD_PARTY_ART.md','game','web-arcade','browser-preview')){
 Copy-Item -LiteralPath (Join-Path $project $node) -Destination $stage -Recurse
}
$file=Join-Path $stage 'project.godot'
$text=[IO.File]::ReadAllText($file)
$text=[regex]::Replace($text,'(?ms)^\[editor_plugins\]\s*.*?(?=^\[|\z)','')
$text=[regex]::Replace($text,'(?m)^[^\r\n]*addons/godot_ai/runtime/game_helper\.gd[^\r\n]*\r?\n','')
if($text -match 'addons/godot_ai/'){throw 'Unexpected editor-addon reference remains in stage; no web export generated.'}
if($SkyhillPark){
 $town='run/main_scene="res://game/town.tscn"'
 if(!$text.Contains($town)){throw 'Could not find the Town entry point in the staged project.'}
 $text=$text.Replace($town,'run/main_scene="res://game/skyhill/skyhill.tscn"')
}
if(Test-Path (Join-Path $stage "browser-preview/loading-shell.html")){
 $text=$text.Replace("[application]",("[application]"+[Environment]::NewLine+"boot_splash/show_image=false"))
}
[IO.File]::WriteAllText($file,$text,[Text.UTF8Encoding]::new($false))
# Only auto-select the verified Willowbrook template beside this Godot.
# Leave the editor installation and the stock export templates untouched.
if($Classic -or $SkyhillPark -or $env:WILLOWBROOK_CLASSIC -eq '1'){
 $shell=Join-Path $stage 'browser-preview/loading-shell.html'
 $html=[IO.File]::ReadAllText($shell)
 if(!$html.Contains('const classicBuild = false;')){throw 'Missing classic build switch.'}
 [IO.File]::WriteAllText($shell,$html.Replace('const classicBuild = false;', 'const classicBuild = true;'),[Text.UTF8Encoding]::new($false))
}else{
 $template=$ExperimentalShaderTemplate
 if(!$template){$template=$env:WILLOWBROOK_WEB_TEMPLATE}
 if(!$template){
  $candidate=Join-Path (Split-Path -Parent $exe) 'willowbrook-web-4.7.2.zip'
  if(Test-Path -LiteralPath $candidate -PathType Leaf){
   $expected=(Get-Content -LiteralPath (Join-Path $stage 'browser-preview/shader-experiment/template.sha256') -Raw).Trim()
   if((Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash -ne $expected){throw 'Unexpected Willowbrook Web template checksum.'}
   $template=$candidate
  }
 }
 if($template){
  & (Join-Path $stage 'browser-preview/shader-experiment/configure.ps1') -Template $template
  Write-Output 'Connected Town with on-demand Web scene shaders.'
 }else{
  Write-Warning 'Connected Town will use stock eager shaders. See browser-preview/shader-experiment/README.md for the on-demand template.'
 }
}
& node (Join-Path $project 'browser-preview/stage-shared-world.mjs') $stage web
if($LASTEXITCODE){throw 'Shared-world staging failed.'}
& $exe --headless --path $stage --import
if($LASTEXITCODE){throw "Godot import failed from $stage."}
$buildArgs=@{Godot=$exe;Out=$output}
& (Join-Path $stage 'browser-preview\build.ps1') @buildArgs
if($LASTEXITCODE){exit $LASTEXITCODE}
Write-Output "Isolated browser export source: $stage (canonical editor project untouched)"
