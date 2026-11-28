# Makes the sounds in sound_list.json with ElevenLabs' sound effects API, on
# Windows with nothing to install (the same job as generate_sounds.py).
#
#   powershell -ExecutionPolicy Bypass -File tools\sounds\generate_sounds.ps1 [-Out C:\path\sound_staging] [-Again] [-Only name,name]
#
# The key comes from the ELEVENLABS_API_KEY user environment variable only and
# is never printed. Each sound lands in <Out>\<folder>\<name>.mp3; ones already
# made are skipped unless -Again.
# Lines with a "voice" (folder radio) are spoken with ElevenLabs text to
# speech instead: voice a and b are two different Aussie site voices, set below.
param([string]$Out = "", [switch]$Again, [string[]]$Only = @())
$Voices = @{ a = "IKne3meq5aSn9XLyUdCD"; b = "N2lVS1w4EtoT3dr4eOWO" }   # (Charlie, Callum)

# (-File hands "a,b" over as one string)
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$key = $env:ELEVENLABS_API_KEY
if (-not $key) { $key = [Environment]::GetEnvironmentVariable('ELEVENLABS_API_KEY', 'User') }
if (-not $key) { Write-Error "Set ELEVENLABS_API_KEY first."; exit 1 }
$key = $key.Trim()
if (-not $Out) { $Out = Join-Path $PSScriptRoot "..\..\..\sound_staging_v2" }
$list = (Get-Content (Join-Path $PSScriptRoot "sound_list.json") -Raw -Encoding UTF8 | ConvertFrom-Json).sounds

$made = 0; $skipped = 0; $failed = @()
foreach ($s in $list) {
    if ($Only.Count -gt 0 -and -not ($Only -contains $s.name)) { continue }
    $dir = Join-Path $Out $s.folder
    $path = Join-Path $dir ($s.name + ".mp3")
    if ((Test-Path $path) -and -not $Again) { $skipped++; continue }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
    $uri = "https://api.elevenlabs.io/v1/sound-generation"
    $body = @{ text = $s.text; duration_seconds = $s.seconds; prompt_influence = 0.5 }
    if ($s.loop) { $body.loop = $true }
    if ($s.voice) {
        $uri = "https://api.elevenlabs.io/v1/text-to-speech/$($Voices[$s.voice])?output_format=mp3_44100_128"
        $body = @{ text = $s.text; model_id = "eleven_multilingual_v2"; voice_settings = @{ stability = 0.45; similarity_boost = 0.75; style = 0.3 } }
    }
    $ok = $false
    for ($try = 0; $try -lt 3 -and -not $ok; $try++) {
        try {
            Invoke-WebRequest -Uri $uri -Method Post `
                -Headers @{ "xi-api-key" = $key; "Accept" = "audio/mpeg" } -ContentType "application/json; charset=utf-8" `
                -Body ([Text.Encoding]::UTF8.GetBytes(($body | ConvertTo-Json -Depth 4))) -OutFile $path -UseBasicParsing -TimeoutSec 120
            $ok = $true
        } catch {
            $code = 0
            if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
            # (an older model may not take "loop": try again without it)
            if (($code -eq 400 -or $code -eq 422) -and $body.ContainsKey("loop")) { $body.Remove("loop"); continue }
            if ($code -eq 429) { Start-Sleep -Seconds (10 * ($try + 1)); continue }
            $failed += "$($s.folder)/$($s.name): HTTP $code $($_.Exception.Message)"
            Write-Host "FAILED $($s.folder)/$($s.name): HTTP $code"
            if (Test-Path $path) { Remove-Item $path }
            break
        }
    }
    if ($ok) {
        $made++
        Write-Host ("made {0}/{1} ({2} KB)" -f $s.folder, $s.name, [int]((Get-Item $path).Length / 1024))
        Start-Sleep -Milliseconds 500
    }
}
Write-Host ""
Write-Host ("{0} made, {1} already there, {2} failed -> {3}" -f $made, $skipped, $failed.Count, (Resolve-Path $Out))
if ($failed.Count -gt 0) { $failed | ForEach-Object { Write-Host $_ }; exit 1 }
