# Rebuilds art/<character>/<character>_frames.tres (the list of animations Godot plays)
# from the image files that exist:
#   art/<character>/idle_<dir>.png                          -> animation "idle_<dir>" (1 frame)
#   art/<character>/<action>_<dir>/<action>_<dir>_<n>.png   -> animation "<action>_<dir>"
#
# Usage:  powershell -File tools\build_sprite_frames.ps1                 (the protagonist)
#         powershell -File tools\build_sprite_frames.ps1 -Character h1   (another character)
# Note: this overwrites the file, so change animation speeds in $Speeds below (or in the
# character's own art/<character>/speeds.txt, lines like "walk=12") rather than in Godot.
param([string] $Character = "protagonist")
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$art = "$root\art\$Character"

# Frames per second for each kind of animation.
$NoLoop = @()          # one-time moves (an attack, an ability): speeds.txt line "noloop=attack,ability"
$Speeds = @{ idle = 5.0; walk = 11.0; run = 18.0; dash = 14.0; crouch = 8.0; crouch_walk = 11.0; aim_pistol_walk = 16.0; aim_rifle_walk = 16.0; aim_pistol = 5.0; aim_rifle = 5.0 }
if (Test-Path "$art\speeds.txt") {
  foreach ($line in Get-Content "$art\speeds.txt") {
    if ($line -match '^\s*([a-z_]+)\s*=\s*([0-9.]+)') { $Speeds[$Matches[1]] = [double]$Matches[2] }
    if ($line -match '^\s*noloop\s*=\s*(.+)$') { $NoLoop = @($Matches[1].Trim() -split '\s*,\s*') }
  }
}

$textures = New-Object System.Collections.Generic.List[string]
$anims = New-Object System.Collections.Generic.List[string]

function Add-Animation($name, $paths, $fps, $loop = $true) {
  $frameEntries = foreach ($p in $paths) {
    $textures.Add($p)
    "{`n`"duration`": 1.0,`n`"texture`": ExtResource(`"$($textures.Count)`")`n}"
  }
  $anims.Add("{`n`"frames`": [" + ($frameEntries -join ", ") + "],`n`"loop`": $(if ($loop) { "true" } else { "false" }),`n`"name`": &`"$name`",`n`"speed`": $fps`n}")
}

foreach ($f in Get-ChildItem $art -Filter "idle_*.png" | Sort-Object Name) {
  Add-Animation $f.BaseName @("res://art/$Character/$($f.Name)") $Speeds["idle"]
}
foreach ($dir in Get-ChildItem $art -Directory | Where-Object { $_.Name -match '^([a-z_]+?)_(n|ne|e|se|s|sw|w|nw)$' } | Sort-Object Name) {
  $action = [regex]::Match($dir.Name, '^([a-z_]+?)_(n|ne|e|se|s|sw|w|nw)$').Groups[1].Value
  $frames = Get-ChildItem $dir.FullName -Filter "*.png" |
    Sort-Object { [int]([regex]::Match($_.BaseName, '(\d+)$').Groups[1].Value) }
  if ($frames.Count -eq 0) { continue }
  $fps = if ($Speeds.ContainsKey($action)) { $Speeds[$action] } else { 10.0 }
  Add-Animation $dir.Name ($frames | ForEach-Object { "res://art/$Character/$($dir.Name)/$($_.Name)" }) $fps (-not ($NoLoop -contains $action))
  Write-Output ("{0}: {1} frames at {2} fps" -f $dir.Name, $frames.Count, $fps)
}

$lines = @('[gd_resource type="SpriteFrames" format=3]', '')
for ($i = 0; $i -lt $textures.Count; $i++) {
  $lines += "[ext_resource type=`"Texture2D`" path=`"$($textures[$i])`" id=`"$($i+1)`"]"
}
$lines += ''
$lines += '[resource]'
$lines += "animations = [" + ($anims -join ", ") + "]"
[System.IO.File]::WriteAllText("$art\${Character}_frames.tres", ($lines -join "`n") + "`n")
Write-Output "Wrote $($anims.Count) animations ($($textures.Count) images) to ${Character}_frames.tres"
