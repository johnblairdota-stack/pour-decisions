# Records game runs with Godot's Movie Maker on John's PC, for the record-and-critique loop.
# Usage (from a CLONE of the repo, never the play folder):
#   powershell -ExecutionPolicy Bypass -File tools\record\record.ps1 -Godot <console exe> -Out <folder> -List <runs.txt>
# runs.txt: one run per line, "name fps maxframes args...", e.g.
#   spire-l8_boom-op 15 4500 --site=spire --startlevel=8 --human=boom
# --play=<job> is a P1 playing that job from the start; --human=<job> is an idle P1 (Macca covers them).
# Runs two at a time. Each run gets a throwaway user folder (APPDATA), so saved progress never
# leaks in. Only the Godot processes this script starts are ever stopped.
param([string]$Godot, [string]$Out, [string]$List, [int]$Parallel = 2, [switch]$KeepAvi, [string]$Ffmpeg = "")
$ErrorActionPreference = "Stop"
# ffmpeg: on the PATH, or given, or the copy next to the clone (round 6: John's PC has none on the
# PATH, so no mp4s and no sheets were made, with no error)
if ($Ffmpeg -eq "") {
  $f = Get-Command ffmpeg -ErrorAction SilentlyContinue
  if ($f) { $Ffmpeg = $f.Source }
  else {
    $near = Get-ChildItem (Join-Path $PSScriptRoot "..\..\..\ffmpeg") -Recurse -Filter ffmpeg.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($near) { $Ffmpeg = $near.FullName }
  }
}
if ($Ffmpeg -eq "") { Write-Warning "No ffmpeg found: the .avi files stay and no mp4s or picture sheets are made. Pass -Ffmpeg <path to ffmpeg.exe>." }
$repo = (Resolve-Path "$PSScriptRoot\..\..").Path
New-Item -ItemType Directory -Force -Path $Out | Out-Null
# Import first: after a git pull, new classes and assets aren't known until Godot has imported them,
# and every run would sit on the first screen (round 5, 6 Dec: 11 wasted videos)
& $Godot --headless --path $repo --import 2>&1 | Out-File (Join-Path $Out "import.log")
$runs = Get-Content $List | Where-Object { $_.Trim() -ne "" -and -not $_.StartsWith("#") }
$live = @()
foreach ($line in $runs) {
  $p = $line.Trim() -split "\s+"
  $name = $p[0]; $fps = $p[1]; $max = $p[2]; $rest = $p[3..($p.Length - 1)]
  while (($live | Where-Object { -not $_.HasExited }).Count -ge $Parallel) { Start-Sleep 5 }
  $ud = Join-Path $env:TEMP ("pdrec_" + $name)
  New-Item -ItemType Directory -Force -Path $ud | Out-Null
  $gargs = @("--path", $repo, "--resolution", "1280x720", "--position", "40,40", "--fixed-fps", $fps, "--write-movie", (Join-Path $Out "$name.avi"),
    "--quit-after", $max, "-s", "res://tools/record/rec_wrap.gd", "--", "--autotest", "--nophones", "--graphics=lite",
    ("--replay=" + (Join-Path $Out "replays")), "--replaytag=$name") + $rest   # (a replay beside each video: tools/replay)
  $env:APPDATA = $ud
  $proc = Start-Process -FilePath $Godot -ArgumentList $gargs -PassThru -WindowStyle Normal `
    -RedirectStandardOutput (Join-Path $Out "$name.log") -RedirectStandardError (Join-Path $Out "$name.err")
  "$(Get-Date -Format HH:mm:ss) started $name pid $($proc.Id)" | Tee-Object -Append (Join-Path $Out "record.log")
  $live += $proc
}
$live | ForEach-Object { $_.WaitForExit() }
# Each raw .avi is about 1 GB: keep an .mp4 for the critics and drop the .avi (-KeepAvi to keep it)
if (-not $KeepAvi -and $Ffmpeg -ne "") {
  Get-ChildItem $Out -Filter *.avi | ForEach-Object {
    $mp4 = [IO.Path]::ChangeExtension($_.FullName, ".mp4")
    & $Ffmpeg -y -loglevel error -i $_.FullName -vf scale=1280:720 -c:v libx264 -crf 26 $mp4
    if ($LASTEXITCODE -eq 0 -and (Test-Path $mp4)) { Remove-Item $_.FullName }
  }
}
# Picture sheets for the "looks wrong" critic (SCAN.md): stills every 3 s, stamped with the video time
# (the Windows Store "python" shortcut isn't a real Python: check it runs)
$py = Get-Command python -ErrorAction SilentlyContinue
$pyOk = $false
if ($py) { try { & $py.Source -c "print(1)" 2>$null | Out-Null; $pyOk = ($LASTEXITCODE -eq 0) } catch { $pyOk = $false } }
if ($pyOk -and $Ffmpeg -ne "") {
  $env:PATH = (Split-Path $Ffmpeg) + ";" + $env:PATH
  & $py.Source (Join-Path $PSScriptRoot "sheets.py") $Out
} else {
  Write-Warning "No picture sheets: needs a real Python and ffmpeg."
}
"$(Get-Date -Format HH:mm:ss) all done" | Tee-Object -Append (Join-Path $Out "record.log")
