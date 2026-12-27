param([Parameter(Mandatory=$true)][string] $Template)
# Called only inside the disposable export tree created by build-account.ps1.
$ErrorActionPreference = 'Stop'
$preview = Split-Path -Parent $PSScriptRoot
$root = Split-Path -Parent $preview
if (Test-Path -LiteralPath (Join-Path $root '.git')) {
 throw 'Configure the disposable Web staging tree, not a checkout.'
}
$zip = (Resolve-Path -LiteralPath $Template).Path.Replace('\','/')
if ([IO.Path]::GetExtension($zip) -ne '.zip' -or !(Test-Path -LiteralPath $zip -PathType Leaf)) {
 throw 'Expected a custom Godot Web release template ZIP.'
}
$preset = Join-Path $root 'export_presets.cfg'
$shell = Join-Path $preview 'loading-shell.html'
$config = [IO.File]::ReadAllText($preset)
$html = [IO.File]::ReadAllText($shell)
$empty = 'custom_template/release=""'
$anchor = 'const engine = new Engine(GODOT_CONFIG);'
if (!$config.Contains($empty) -or !$config.Contains('variant/thread_support=false') -or !$html.Contains($anchor)) {
 throw 'Expected the standard Willowbrook single-thread Web Preview preset and shell.'
}
$option = @"
if (new URLSearchParams(location.search).get('lazy-scene') === '1') {
		GODOT_CONFIG.args.push('--', '--willowbrook-lazy-scene');
	}
	const engine = new Engine(GODOT_CONFIG);
"@
$utf8 = [Text.UTF8Encoding]::new($false)
[IO.File]::WriteAllText($preset, $config.Replace($empty, 'custom_template/release="' + $zip + '"'), $utf8)
[IO.File]::WriteAllText($shell, $html.Replace($anchor, $option), $utf8)
