# Runs tests\RunTests.ahk with AutoHotkey v2 and prints its results.
# Usage: pwsh -File tests\Run-Tests.ps1 [-Filter "part of a test name"] [-FailuresOnly]
# -AutoHotkey "path\to\AutoHotkey64.exe" when it is not found by itself.
param([string]$Filter = '', [switch]$FailuresOnly, [string]$AutoHotkey = '')
$ErrorActionPreference = 'Stop'
# AutoHotkey v2 is often installed for one user only, without admin rights, so it is not always in
# Program Files. Look where Explorer looks: the program that opens .ahk files for this user.
function Find-AutoHotkey {
    $tried = @($AutoHotkey, $env:AHK_PATH,
        (Join-Path $env:ProgramFiles 'AutoHotkey\v2\AutoHotkey64.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\AutoHotkey\v2\AutoHotkey64.exe')) | Where-Object { $_ }
    foreach ($p in $tried) { if (Test-Path -LiteralPath $p) { return $p } }
    $cmd = Get-Command AutoHotkey64.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    Add-Type -Namespace Win -Name Assoc -MemberDefinition '[DllImport("shlwapi.dll", CharSet = CharSet.Unicode)] public static extern int AssocQueryString(int flags, int str, string assoc, string verb, System.Text.StringBuilder outText, ref int size);'
    $text = New-Object Text.StringBuilder 1024; $size = 1024
    if ([Win.Assoc]::AssocQueryString(0, 2, '.ahk', 'open', $text, [ref]$size) -eq 0) {   # 2: the program
        $exe = $text.ToString()
        if ((Split-Path $exe -Leaf) -eq 'AutoHotkey64.exe') { return $exe }
        # The v2 installer opens scripts with its launcher (UX\AutoHotkeyUX.exe); v2 sits beside UX.
        foreach ($dir in @((Split-Path $exe), (Split-Path (Split-Path $exe)))) {
            $p = Join-Path $dir 'v2\AutoHotkey64.exe'
            if (Test-Path -LiteralPath $p) { return $p }
        }
        $tried += "$exe (opens .ahk files)"
    }
    throw "AutoHotkey v2 not found. Looked at:`n  $($tried -join "`n  ")`nRun again with -AutoHotkey `"path\to\AutoHotkey64.exe`"."
}
$ahk = Find-AutoHotkey
# MeetingRecorder.ahk cannot be included without starting the app. Copy the functions the tests
# call to a temp file; RunTests.ahk includes it from there. A function must start at column 0
# with "Name(...) {" and end with the first "}" at column 0.
$testDir = Join-Path ([IO.Path]::GetTempPath()) 'MeetingRecorder-tests'
New-Item -ItemType Directory -Force $testDir | Out-Null
$app = [IO.File]::ReadAllText((Join-Path $PSScriptRoot '..\MeetingRecorder.ahk'))
$functions = 'HelpTopics', 'TeamsCallActive', 'RegQword', 'PickMeeting', 'ComDateToStamp', 'RecordingName', 'NoticeBox',
    'TranscriptText', 'SubtitleText', 'Clock', 'SortSegments', 'TranscriptPath', 'FindTranscriber',
    'TranscribeCommand', 'ReadSegments', 'WriteTranscript', 'NoticeView', 'RecordingKind', 'BuildTrayMenu',
    'TrayStatusText', 'SetTrayStatus', 'HelpShot', 'HelpPage', 'AboutText', 'MakePanel', 'MakeNotice', 'LayoutNotice',
    'MakeSettings', 'MakeHelp', 'MakeAbout', 'PanelLines', 'RecordingTitle', 'FitHeight',
    'SaveMeetingHint', 'MeetingHint', 'BuildRecordingsMenu', 'RecentRecordings', 'RecentLabel',
    'TranscribeLine', 'NoticeLinks', 'TrayActionText', 'SetTrayAction', 'TrayClick', 'TranscribeTip','RingBitmap', 'TrayRingIcon', 'StartGdiplus', 'SetMarquee',
    'MicList', 'SpeakerList', 'SpeakerChoice', 'SourceItems', 'MicChoice', 'MicMeterOpen', 'MicMeterPeak', 'MicMeterClose', 'MicName', 'MicMuted', 'ShowLevel', 'ModelChoice',
    'CallAction', 'StartAgain', 'RecordingLines', 'NameLine', 'NoticeName', 'MakeRename', 'RenameRecording', 'CleanTitle', 'SetPanelName', 'SetPanelLevels', 'LayoutPanel', 'DiscardRecording', 'ReplaceNotice', 'WriteLog', 'SetStartWithWindows', 'QueuePlace', 'QueueRemove', 'LimitStep', 'LimitText', 'LimitClock', 'NextPart', 'TellNotice', 'TellText', 'SetPanelTell', 'MakeWelcome', 'RecordChoice', 'SetPanelOnlyMe', 'SaveQueue', 'LoadQueue'
$code = foreach ($name in $functions) {
    $m = [regex]::Match($app, "(?ms)^$name\([^)\r\n]*\) \{.*?^\}")
    if ($m.Success) { $m.Value } else { "$name(*) {`n    throw Error(`"No $name() function in MeetingRecorder.ahk`")`n}" }
}
[IO.File]::WriteAllText((Join-Path $testDir 'AppFunctions.ahk'), ($code -join "`n`n"), [Text.UTF8Encoding]::new($true))
$out = [IO.Path]::GetTempFileName()
$err = [IO.Path]::GetTempFileName()
try {
    $p = Start-Process $ahk -ArgumentList '/ErrorStdOut', "`"$PSScriptRoot\RunTests.ahk`"", "`"$Filter`"" `
        -NoNewWindow -Wait -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
    $lines = @(Get-Content $out -Encoding UTF8) + @(Get-Content $err -Encoding UTF8)
    if ($FailuresOnly) { $lines = $lines | Where-Object { $_ -notmatch '^PASS  ' } }
    $lines | Where-Object { $_ -ne $null }
    exit $p.ExitCode
} finally {
    Remove-Item $out, $err -ErrorAction SilentlyContinue
}
