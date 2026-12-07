# Turns extracted video frames (f000.png, f001.png, ...) into a seamlessly looping image
# sequence for Godot: the last few frames are blended into the first few so the loop
# has no visible jump. Saves JPGs (small files) set to import with GPU compression.
#
# Usage: powershell -File tools\make_menu_loop.ps1 -Frames <folder of fNNN.png> -Out art\ui\menu_bg [-Blend 8]
param([Parameter(Mandatory)][string]$Frames, [Parameter(Mandatory)][string]$Out, [int]$Blend = 8, [int]$Quality = 92)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing
$files = Get-ChildItem $Frames -Filter "f*.png" | Sort-Object Name
$N = $files.Count; $F = $Blend
New-Item -ItemType Directory -Force $Out | Out-Null
Get-ChildItem $Out -Filter "menu_*" | Remove-Item
$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$params = New-Object System.Drawing.Imaging.EncoderParameters 1
$params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$Quality)
$k = 0
for ($i = $F; $i -lt $N; $i++) {
  $bmp = [System.Drawing.Bitmap]::FromFile($files[$i].FullName)
  $j = $i - ($N - $F)
  if ($j -ge 0) {
    # Blend toward the start of the clip.
    $start = [System.Drawing.Bitmap]::FromFile($files[$j].FullName)
    $mix = New-Object System.Drawing.Bitmap $bmp.Width, $bmp.Height
    $g = [System.Drawing.Graphics]::FromImage($mix)
    $g.DrawImage($bmp, 0, 0, $bmp.Width, $bmp.Height)
    $cm = New-Object System.Drawing.Imaging.ColorMatrix
    $cm.Matrix33 = [single](($j + 1) / ($F + 1))
    $ia = New-Object System.Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($cm)
    $g.DrawImage($start, (New-Object System.Drawing.Rectangle 0, 0, $bmp.Width, $bmp.Height), 0, 0, $bmp.Width, $bmp.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
    $g.Dispose(); $start.Dispose(); $bmp.Dispose(); $bmp = $mix
  }
  $name = "menu_{0:D3}.jpg" -f $k
  $bmp.Save("$Out\$name", $codec, $params); $bmp.Dispose()
  Set-Content -Encoding ascii "$Out\$name.import" "[remap]`r`n`r`nimporter=`"texture`"`r`ntype=`"CompressedTexture2D`"`r`n`r`n[params]`r`n`r`ncompress/mode=2`r`ncompress/high_quality=false`r`nmipmaps/generate=false`r`n"
  $k++
}
Write-Output "Wrote $k looping frames to $Out"
