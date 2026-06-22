# Re-download KayKit character models if they are missing from the project.
$base = "https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/main/addons/kaykit_character_pack_adventures/Characters/gltf"
$chars = Join-Path $PSScriptRoot "assets\characters"
$sounds = Join-Path $PSScriptRoot "assets\sounds"
New-Item -ItemType Directory -Force -Path $chars, $sounds | Out-Null

$files = @{
    "$chars\Knight.glb" = "$base/Knight.glb"
    "$chars\Rogue.glb" = "$base/Rogue.glb"
    "$chars\Knight_knight_texture.png" = "$base/knight_texture.png"
    "$chars\Rogue_rogue_texture.png" = "$base/rogue_texture.png"
}

foreach ($entry in $files.GetEnumerator()) {
    if (-not (Test-Path $entry.Key) -or (Get-Item $entry.Key).Length -lt 1000) {
        Write-Host "Downloading $($entry.Key)..."
        Invoke-WebRequest -Uri $entry.Value -OutFile $entry.Key
    }
}

$gun = Join-Path $sounds "gunshot.wav"
if (-not (Test-Path $gun)) {
    Write-Host "Generating placeholder gunshot.wav..."
    python -c @"
import math, struct, wave
path = r'$gun'
rate = 22050
samples = []
for i in range(int(rate * 0.18)):
    t = i / rate
    env = math.exp(-t * 28)
    noise = (hash(i) % 2000 - 1000) / 1000.0
    tone = math.sin(2 * math.pi * 180 * t) * math.exp(-t * 40)
    v = max(-1.0, min(1.0, (noise * 0.55 + tone * 0.45) * env))
    samples.append(int(v * 32767))
with wave.open(path, 'w') as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
    w.writeframes(b''.join(struct.pack('<h', s) for s in samples))
"@
}

Write-Host "Assets ready."
