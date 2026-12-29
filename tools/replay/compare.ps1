# Opens compare.html with every filmed set already there: pick the old and new version and the
# scene from lists, no folders to open. Serves Documents\PourDecisions-takes on localhost only.
# Usage: powershell -ExecutionPolicy Bypass -File tools\replay\compare.ps1
# Leave the window open while you compare; close it to stop.
param([string]$Takes = "$env:USERPROFILE\Documents\PourDecisions-takes", [int]$Port = 8093, [switch]$NoOpen)
$ErrorActionPreference = "Stop"
$me = Split-Path -Parent $MyInvocation.MyCommand.Path
$page = Join-Path $me "compare.html"
$root = (Resolve-Path $Takes).Path.TrimEnd('\')
$http = New-Object System.Net.HttpListener
$http.Prefixes.Add("http://localhost:$Port/")
try { $http.Start() } catch {
  # (already running: just open the page)
  if (-not $NoOpen) { Start-Process "http://localhost:$Port/" }
  exit 0
}
Write-Host "Compare page: http://localhost:$Port/   (sets from $root)  Close this window to stop."
if (-not $NoOpen) { Start-Process "http://localhost:$Port/" }
$types = @{ ".html" = "text/html; charset=utf-8"; ".json" = "application/json"; ".jsonl" = "text/plain; charset=utf-8"; ".txt" = "text/plain; charset=utf-8"; ".jpg" = "image/jpeg" }
function Send($ctx, [byte[]]$bytes, [string]$type, [int]$code = 200) {
  $r = $ctx.Response; $r.StatusCode = $code; $r.ContentType = $type; $r.ContentLength64 = $bytes.Length
  $r.AddHeader("Cache-Control", "no-cache")
  try { $r.OutputStream.Write($bytes, 0, $bytes.Length) } catch {} finally { $r.OutputStream.Close() }
}
function SendJson($ctx, $obj) { Send $ctx ([Text.Encoding]::UTF8.GetBytes(($obj | ConvertTo-Json -Depth 5 -Compress))) "application/json" }
while ($http.IsListening) {
  $ctx = $http.GetContext()
  try {
    $path = [Uri]::UnescapeDataString($ctx.Request.Url.AbsolutePath)
    if ($path -eq "/" -or $path -eq "/compare.html") {
      Send $ctx ([IO.File]::ReadAllBytes($page)) $types[".html"]
    } elseif ($path -eq "/sets") {
      # every set (a folder with set.txt or take folders) and its takes that have a log
      $sets = @()
      foreach ($d in Get-ChildItem $root -Directory | Sort-Object Name) {
        $takes = @(Get-ChildItem $d.FullName -Directory | Where-Object { Test-Path (Join-Path $_.FullName "log.jsonl") } | Sort-Object Name | ForEach-Object { $_.Name })
        if ($takes.Count -eq 0) { continue }
        $note = ""; $st = Join-Path $d.FullName "set.txt"
        if (Test-Path $st) { $note = [string](Get-Content $st -TotalCount 1) }
        $sets += [pscustomobject]@{ name = $d.Name; note = $note; time = $d.CreationTime.ToString("s"); takes = ($takes -join "|") }
      }
      SendJson $ctx @{ sets = $sets }
    } elseif ($path -eq "/list") {
      # the files of one take: /list?d=<set>/<take>
      $rel = $ctx.Request.QueryString["d"] -replace "/", "\"
      $full = [IO.Path]::GetFullPath((Join-Path $root $rel))
      if (-not $full.StartsWith($root + "\")) { Send $ctx ([byte[]]@()) "text/plain" 403; continue }
      $files = @(Get-ChildItem $full -File | ForEach-Object { $_.Name })
      $fr = Join-Path $full "frames"
      if (Test-Path $fr) { $files += @([IO.Directory]::GetFiles($fr, "f_*.jpg") | ForEach-Object { "frames/" + [IO.Path]::GetFileName($_) }) }
      SendJson $ctx @{ files = $files }
    } elseif ($path.StartsWith("/f/")) {
      $full = [IO.Path]::GetFullPath((Join-Path $root ($path.Substring(3) -replace "/", "\")))
      if (-not $full.StartsWith($root + "\") -or -not (Test-Path $full -PathType Leaf)) { Send $ctx ([byte[]]@()) "text/plain" 404; continue }
      $t = $types[[IO.Path]::GetExtension($full).ToLower()]; if (-not $t) { $t = "application/octet-stream" }
      Send $ctx ([IO.File]::ReadAllBytes($full)) $t
    } else { Send $ctx ([byte[]]@()) "text/plain" 404 }
  } catch { try { Send $ctx ([Text.Encoding]::UTF8.GetBytes("$_")) "text/plain" 500 } catch {} }
}
