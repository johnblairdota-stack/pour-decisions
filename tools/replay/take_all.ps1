# Film every compare scene (tools/replay/scenes.txt) for one version of the game, on John's PC.
# Usage (from the play folder or a clone):
#   powershell -ExecutionPolicy Bypass -File tools\replay\take_all.ps1 -Ref play
#   powershell -ExecutionPolicy Bypass -File tools\replay\take_all.ps1 -Ref r20261221-1022
#   powershell -ExecutionPolicy Bypass -File tools\replay\take_all.ps1 -Ref main -Scenes rl_slump,rl_poker
# -Ref play films the play folder as it is (the build John plays). Any other -Ref (a release tag,
# a commit, "main") is cloned into a temp folder first and filmed with today's recorder.
# Sets land in Documents\PourDecisions-takes\<ref>\ with set.txt saying which scenes started.
# Open two sets in tools\replay\compare.html. Godot windows open while it films: run it when
# nobody's playing. Only the Godot processes this script starts are ever stopped.
param([string]$Ref = "play", [string]$Godot = "", [string]$Out = "$env:USERPROFILE\Documents\PourDecisions-takes",
      [string[]]$Scenes = @(), [int]$Parallel = 2, [int]$Minutes = 20,
      [string]$Play = "$env:USERPROFILE\Documents\PourDecisions",
      [string]$Repo = "https://github.com/johnblairdota-stack/pour-decisions.git")
$ErrorActionPreference = "Stop"
$me = Split-Path -Parent $MyInvocation.MyCommand.Path
if ($Godot -eq "") {
  $g = Get-ChildItem "$env:USERPROFILE\Downloads" -Recurse -Filter "Godot_v4.7*_win64_console.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($null -eq $g) { throw "no Godot found: pass -Godot <path to the console exe>" }
  $Godot = $g.FullName
}
# the scenes
$lines = Get-Content (Join-Path $me "scenes.txt") | Where-Object { $_.Trim() -ne "" -and -not $_.TrimStart().StartsWith("#") }
$all = @{}; $order = @()
foreach ($l in $lines) {
  $p = ($l -replace "\s+#.*$", "").Trim() -split "\s+"
  $all[$p[0]] = $p[1..($p.Length - 1)]; $order += $p[0]
}
if ($Scenes.Count -gt 0) { $order = $Scenes }
# the version
if ($Ref -eq "play") {
  $dir = $Play
  $tag = "play-" + ((Get-Content (Join-Path $Play "build.txt") -ErrorAction SilentlyContinue) -split " ")[0]
} else {
  $dir = Join-Path $env:TEMP ("pd_take_" + ($Ref -replace "[^A-Za-z0-9_.-]", "_"))
  if (-not (Test-Path $dir)) {
    git clone --quiet $Repo $dir
    git -C $dir checkout --quiet $Ref
    if ($LASTEXITCODE -ne 0) { throw "no version '$Ref' in the repo" }
  }
  $sha = (git -C $dir rev-parse --short HEAD).Trim()
  Set-Content -Path (Join-Path $dir "build.txt") -Value ("$Ref $sha " + (git -C $dir log -1 --format=%cs HEAD).Trim()) -Encoding ascii
  New-Item -ItemType Directory -Force -Path (Join-Path $dir "tools\replay") | Out-Null
  Copy-Item (Join-Path $me "..\..\scripts\replay_rec.gd") (Join-Path $dir "tools\replay\_rec.gd") -Force
  Copy-Item (Join-Path $me "take_wrap.gd") (Join-Path $dir "tools\replay\take_wrap.gd") -Force
  if (-not (Test-Path (Join-Path $dir ".take_imported"))) {
    & $Godot --headless --path $dir --import 2>&1 | Out-Null
    New-Item -ItemType File -Path (Join-Path $dir ".take_imported") | Out-Null
  }
  $tag = "$Ref-$sha"
}
$tag = $tag -replace "[^A-Za-z0-9_.-]", "_"
$set = Join-Path $Out ($Ref -replace "[^A-Za-z0-9_.-]", "_")
New-Item -ItemType Directory -Force -Path $set | Out-Null
"version $Ref ($tag), filmed $(Get-Date -Format 'yyyy-MM-dd HH:mm')" | Set-Content (Join-Path $set "set.txt")
$live = @()
function Report($r) {
  $d = Get-ChildItem $set -Directory | Where-Object { $_.Name -like "*-$($r.Scene)@*" } | Sort-Object Name | Select-Object -Last 1
  $log = if ($null -ne $d) { Join-Path $d.FullName "log.jsonl" } else { "" }
  $line = if ($log -ne "" -and (Select-String -Path $log -Pattern '"take_end"' -Quiet)) { "$($r.Scene) ok $($d.Name)" }
    elseif ($log -ne "" -and (Select-String -Path $log -Pattern '"take_start"' -Quiet)) { "$($r.Scene) CUT SHORT by the time limit $($d.Name)" }
    else { "$($r.Scene) NEVER STARTED (see $($r.Scene).log)" }
  Add-Content (Join-Path $set "set.txt") $line; Write-Host $line
}
foreach ($s in $order) {
  if (-not $all.ContainsKey($s)) { Write-Host "no scene $s"; continue }
  while (($live | Where-Object { -not $_.Proc.HasExited }).Count -ge $Parallel) {
    foreach ($r in $live) {
      if (-not $r.Proc.HasExited -and ((Get-Date) - $r.Start).TotalMinutes -gt $Minutes) { Stop-Process -Id $r.Proc.Id -Force }
    }
    Start-Sleep 5
  }
  foreach ($r in @($live | Where-Object { $_.Proc.HasExited -and -not $_.Done })) { Report $r; $r.Done = $true }
  $ud = Join-Path $env:TEMP ("pdtake_" + $s); New-Item -ItemType Directory -Force -Path $ud | Out-Null
  $env:APPDATA = $ud
  # (a minimized window stops drawing in the menu and free-roam scenes, and their takes came out as one
  # frame held for most of the clip: clip review round 8. So a normal window, parked off the screen)
  $gargs = @("--path", $dir, "--resolution", "1280x720", "--position", "-3000,0", "--fixed-fps", "30", "-s", "res://tools/replay/take_wrap.gd", "--",
    "--autotest", "--nophones", "--replay=$set", "--replaytag=$s@$tag", "--replayfps=10") + $all[$s]
  $proc = Start-Process -FilePath $Godot -ArgumentList $gargs -PassThru -WindowStyle Normal `
    -RedirectStandardOutput (Join-Path $set "$s.log") -RedirectStandardError (Join-Path $set "$s.err")
  $live += [pscustomobject]@{ Scene = $s; Proc = $proc; Start = Get-Date; Done = $false }
  Write-Host "$(Get-Date -Format HH:mm:ss) filming $s (pid $($proc.Id))"
}
while (($live | Where-Object { -not $_.Proc.HasExited }).Count -gt 0) {
  foreach ($r in $live) { if (-not $r.Proc.HasExited -and ((Get-Date) - $r.Start).TotalMinutes -gt $Minutes) { Stop-Process -Id $r.Proc.Id -Force } }
  Start-Sleep 5
}
foreach ($r in @($live | Where-Object { -not $_.Done })) { Report $r; $r.Done = $true }
Write-Host "set: $set"
