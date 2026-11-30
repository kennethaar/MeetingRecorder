# Feeds audio to the capture engine's buffer faster than the PC clock reads it (#22).
# Usage: powershell -File tests\Feed-Drift.ps1 -Deps <backend-2.2.1 folder>
# Prints one line per case: <case> error=<message or none> dropped=<s> lost=<s> lag=<s>
param([Parameter(Mandatory)][string]$Deps)
$ErrorActionPreference = 'Stop'
$core = Join-Path $Deps 'NAudio.core.dll'; $wasapi = Join-Path $Deps 'NAudio.wasapi.dll'
[Reflection.Assembly]::LoadFrom($core) | Out-Null; [Reflection.Assembly]::LoadFrom($wasapi) | Out-Null
$net = [Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()
$facade = @((Join-Path $net 'netstandard.dll'), (Join-Path $net 'Facades\netstandard.dll')) | Where-Object { Test-Path $_ } | Select-Object -First 1
Add-Type -Path (Join-Path $PSScriptRoot '..\Capture.cs') -ReferencedAssemblies @($core, $wasapi, $facade, 'System.dll', 'System.Core.dll')

# A speaker's mix format: 48 kHz, 32-bit float, stereo (8 bytes a frame).
$format = [NAudio.Wave.WaveFormat]::CreateIeeeFloatWaveFormat(48000, 2)
$second = 48000 * 8
function Report($name, $feed, $err) {
    $lag = $feed.BufferedSeconds
    [Console]::Out.WriteLine(('{0} error={1} dropped={2:0.0} lost={3:0.0} lag={4:0.0}' -f $name, $err, $feed.DroppedSeconds, $feed.LostSeconds, $lag).Replace(',', '.'))
}

# 1. The speaker's clock runs 0.3% fast for an hour, as a sound card may: the old 10-second
#    buffer filled up after about 55 minutes and ended the recording.
$feed = New-Object AudioFeed($format); $err = 'none'
$fast = New-Object byte[] ([int]([Math]::Round(48000 * 1.003)) * 8); $read = New-Object byte[] ($second / 10)
try {
    for ($s = 0; $s -lt 3600; $s++) {
        $feed.Add($fast, 0, $fast.Length)
        for ($i = 0; $i -lt 10; $i++) { [void]$feed.Read($read, 0, $read.Length) }
    }
} catch { $err = $_.Exception.InnerException.Message; if (!$err) { $err = $_.Exception.Message } }
Report 'fast-hour' $feed $err

# 2. The PC is too busy to read for longer than the buffer holds: audio is lost, the recording goes on.
$feed = New-Object AudioFeed($format); $err = 'none'
$one = New-Object byte[] $second
try {
    for ($s = 0; $s -lt 100; $s++) { $feed.Add($one, 0, $one.Length) }
    for ($s = 0; $s -lt 10; $s++) { [void]$feed.Read($read, 0, $read.Length) }
} catch { $err = $_.Exception.InnerException.Message; if (!$err) { $err = $_.Exception.Message } }
Report 'stalled' $feed $err
