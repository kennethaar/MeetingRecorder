#Requires AutoHotkey v2.0
#NoTrayIcon
#SingleInstance Off
; A warning dialog would hang the run; print warnings instead.
#Warn All, StdOut
#Warn LocalSameAsGlobal, Off
; Run-Tests.ps1 copies the app functions the tests call out of MeetingRecorder.ahk to this temp file.
#Include %A_Temp%\MeetingRecorder-tests\AppFunctions.ahk
#Include %A_ScriptDir%\..\WhatsNew.generated.ahk

; Usage: pwsh -NoProfile -File tests\Run-Tests.ps1 [-Filter "part of a test name"]
Root := RegExReplace(A_ScriptDir, "\\[^\\]+$")
Filter := A_Args.Length ? A_Args[1] : ""
Tests := [
    ["App script loads without errors or warnings (#2)", TestAppLoads],
    ["Every click handler takes all the arguments a click passes (#37)", TestClickHandlers],
    ["Version matches newest changelog entry", TestVersion],
    ["Changelog format", TestChangelogFormat],
    ["Changelog items name a help topic", TestChangelogTopics],
    ["Help topics stay short", TestHelpLimits],
    ["Help legend selectors name real controls", TestLegendSelectors],
    ["In-app changelog copy is current", TestWhatsNewCurrent],
    ["Recovery repairs partial recordings", TestRecovery],
    ["Audio backend setup reaches Ready on .NET 4.8 (#4)", TestBackendSetup],
    ["Others is recorded from whichever speaker plays the call, and its level is reported (#13, #24)", TestOthersFromAnySpeaker],
    ["The panel shows how loud Others and Me are while recording (#24)", TestPanelLevels],
    ["Settings lets you pick the microphone and shows how loud it is (#14)", TestMicSettings],
    ["Recording uses the chosen microphone, or the Windows default when it is missing (#14)", TestMicRecording],
    ["Settings lets you pick the speakers for Others, all of them by default (#36)", TestSpeakerSettings],
    ["Recording uses only the chosen speakers, or all of them when they are missing (#36)", TestChosenSpeakers],
    ["Tell the others copies a notice for the meeting chat, only when you click it (#38)", TestTellOthers],
    ["Only me: the first start asks, Settings keeps it, and the speakers are not recorded (#39)", TestOnlyMe],
    ["Only me: the transcript skips the silent Others side (#39)", TestOnlyMeTranscript],
    ["Clock drift or a busy PC never ends a recording (#22)", TestDriftKeepsRecording],
    ["Settings lets you pick the speech model, Fast by default, and Transcribe uses it (#15)", TestModelSettings],
    ["Start with Windows is on by default and keeps a shortcut in the Startup folder (#20)", TestStartWithWindows],
    ["Settings has Open log file and Repair audio backend; Repair is greyed out while recording (#30)", TestSettingsTroubleshooting],
    ["Teams call is found from microphone use (#5)", TestTeamsDetection],
    ["A Teams call is recorded at once: Keep or Discard, and kept if you never answer (#17)", TestCallRecordsAtOnce],
    ["A recording that stops early during a Teams call starts again at once (#22)", TestCallRestartsAfterEarlyStop],
    ["Half an hour before the time limit the panel offers Keep going; past one file it goes on in a new part (#40)", TestTimeLimit],
    ["Rename a recording while recording or after, by typing or picking a meeting (#25)", TestRename],
    ["Recording is named after the meeting running now (#5)", TestMeetingName],
    ["Outlook dates are read in any locale (#5)", TestComDate],
    ["Questions from the Recording saved window show on top of it (#6)", TestNoticeBoxOnTop],
    ["Transcript says who spoke when, as text and subtitles (#7)", TestTranscriptText],
    ["Meeting title and attendees become the transcript hint (#10)", TestMeetingHint],
    ["WhisperX is found in this app's or PodcastClipper's install (#7)", TestFindTranscriber],
    ["Transcribing goes on while the app reads its progress (#7)", TestStatusWhileRead],
    ["A recording is transcribed on this PC into Others and Me, and picks up where it stopped (#7, #12)", TestTranscribeSpeech],
    ["Me leaves out the echo of what others said from the speakers (#27)", TestEchoLeftOut],
    ["Transcribing needs less memory: smaller batches when it runs out, a smaller Norwegian word-timing model (#26)", TestOutOfMemoryRetry],
    ["Transcribing shows its steps, a moving bar while getting ready, and a ring on the tray icon (#12)", TestTranscribeProgress],
    ["A model download shows how much is done and the time left; the word-timing model downloads in the background (#16)", TestModelDownload],
    ["Recording saved window says what is new and offers to transcribe again (#8)", TestNoticeView],
    ["Recordings are transcribed one at a time, in the order they were saved (#34)", TestTranscribeQueue],
    ["After a restart, the stopped and waiting transcriptions go on, in order (#28)", TestQueueAfterRestart],
    ["A new Recording saved window while transcribing shows no errors (#18)", TestNoticeReplaced],
    ["Tray menu shows transcribing, recordings, Help and About (#8)", TestTrayMenu],
    ["Tray menu › Recordings lists the newest recordings to open (#11)", TestRecentRecordings],
    ["Help shows short lines, a numbered picture of the window and a More fold; About shows the version (#8, #29)", TestHelpAndAbout],
    ["App icon is used on the tray, windows and toasts (#8)", TestAppIcon],
    ["Every window is laid out cleanly: no clipped text, gaps or stray buttons (#9)", TestWindowLayout],
    ["Panel and Recording saved window speak plainly (#9)", TestPlainWords],
    ["The log file has one timed line per event and rotates, keeping 3 older files (#21)", TestLogRotation],
]
Failures := 0, Ran := 0
for t in Tests {
    if Filter != "" && !InStr(t[1], Filter)
        continue
    Ran++
    try {
        t[2]()
        Out("PASS  " t[1])
    } catch as e {
        Failures++
        Out("FAIL  " t[1] "`n      " e.Message)
    }
}
Out(Format("`n{} run, {} failed", Ran, Failures))
ExitApp(Failures ? 1 : 0)

; ---------------------------------------------------------------- tests

; Bug #2: a syntax error kept the app from starting, and an unknown function
; (DriveSpaceFree) made every recording fail. /validate loads without running;
; a temp copy gets #Warn ... StdOut so warnings print instead of opening a dialog.
; #37: the Recording saved window failed with "Invalid callback function" when a recording was
; saved. A Link's Click passes three arguments (control, id, href); a handler written for two is
; refused when it is attached, which only happens with the window open, so loading the script did
; not catch it. Every Click handler written in place must end in * to take what it does not use.
TestClickHandlers() {
    src := FileRead(Root "\MeetingRecorder.ahk", "UTF-8")
    bad := [], pos := 1
    while pos := RegExMatch(src, 'OnEvent\("Click",\s*\(([^)]*)\)\s*=>', &m, pos) {
        if !RegExMatch(m[1], "\*\s*$")
            bad.Push(m[0])
        pos += m.Len
    }
    Check(!bad.Length, "Click handlers that refuse the extra arguments:`n" Join(bad))
}

TestAppLoads() {
    base := A_Temp "\MeetingRecorder-validate-" A_TickCount
    try {
        FileAppend("#Warn VarUnset, StdOut`n" FileRead(Root "\MeetingRecorder.ahk", "UTF-8"), base ".ahk", "UTF-8")
        code := RunWait(A_ComSpec ' /c "' Q(A_AhkPath) " /ErrorStdOut /validate " Q(base ".ahk") " > " Q(base ".txt") ' 2>&1"', Root, "Hide")
        text := Trim(FileRead(base ".txt"), " `r`n")
        Check(code = 0 && text = "", "Exit " code ": " text)
    } finally {
        try FileDelete(base ".*")
    }
}

TestVersion() {
    src := FileRead(Root "\MeetingRecorder.ahk", "UTF-8")
    pos := 1, found := []
    while pos := RegExMatch(src, 'm)^AppVersion := "([^"]*)"', &m, pos) {
        found.Push(m[1])
        pos += m.Len
    }
    Check(found.Length = 1, "Expected one AppVersion in MeetingRecorder.ahk, found " found.Length)
    Check(RegExMatch(found[1], "^\d+\.\d+\.\d+$"), "AppVersion is not X.Y.Z: " found[1])
    newest := ReadChangelog()[1].version
    Check(found[1] = newest, "AppVersion " found[1] " differs from newest changelog " newest)
}

TestChangelogFormat() {
    versions := ReadChangelog()
    Check(versions.Length, "CHANGELOG.md has no versions")
    for i, v in versions {
        Check(RegExMatch(v.version, "^\d+\.\d+\.\d+$"), "Bad version: " v.version)
        Check(RegExMatch(v.date, "^\d{4}-\d{2}-\d{2}$") && IsTime(StrReplace(v.date, "-")), "Bad date for " v.version ": " v.date)
        Check(v.items.Length, v.version " has no items")
        for item in v.items
            Check(RegExMatch(item, "^- [^:]+: \S.* \(#\d+\)\.?$"), "Item must be '- Topic: text (#N)': " item)
        if i > 1
            Check(CompareVersions(versions[i - 1].version, v.version) > 0, "Not newest first: " versions[i - 1].version " before " v.version)
    }
}

TestChangelogTopics() {
    titles := Map()
    titles.CaseSense := false
    for topic in HelpTopics()
        titles[topic.title] := true
    for v in ReadChangelog()
        for item in v.items {
            RegExMatch(item, "^- ([^:]+):", &m)
            Check(m && titles.Has(m[1]), "No help topic named '" (m ? m[1] : item) "' (" v.version ")")
        }
}

TestHelpLimits() {
    ids := Map()
    for topic in HelpTopics() {
        for field in ["id", "title", "words", "what", "steps", "keys", "legend"]
            Check(topic.HasOwnProp(field), "Topic " (topic.HasOwnProp("id") ? topic.id : "?") " lacks " field)
        Check(!ids.Has(topic.id), "Duplicate topic id " topic.id)
        ids[topic.id] := true
        Check(topic.steps.Length <= 6, topic.id ": " topic.steps.Length " steps, max 6")
        words := WordCount(topic.what)
        for s in topic.steps
            words += WordCount(s)
        for k in topic.keys
            words += WordCount(k[1]) + WordCount(k[2])
        for l in topic.legend
            words += WordCount(l[2])
        Check(words < 90, topic.id ": " words " words before More, must be under 90")
        ; #29: the detail below More is a list of short items, not a long paragraph.
        if topic.HasOwnProp("more") {
            Check(topic.more is Array, topic.id ": more must be a list of short items (#29)")
            for item in topic.more
                Check(WordCount(item) <= 25, topic.id ": a More item has " WordCount(item) " words, max 25 (#29): " item)
        }
    }
}

TestLegendSelectors() {
    src := FileRead(Root "\MeetingRecorder.ahk", "UTF-8")
    for topic in HelpTopics()
        for l in topic.legend {
            sel := l[1]
            if SubStr(sel, 1, 1) = "?"
                continue
            Check(RegExMatch(sel, "^(\w+)\.(\w+)$", &m), topic.id ": selector must be Window.Control: " sel)
            Check(topic.HasOwnProp("view") && topic.view = m[1], topic.id ": selector " sel " is not on view " (topic.HasOwnProp("view") ? topic.view : "(none)"))
            Check(RegExMatch(src, "\bv" m[2] "\b"), topic.id ": no control named v" m[2])
        }
}

TestWhatsNewCurrent() {
    code := RunWait(PowerShell() " -File " Q(Root "\tools\Build-WhatsNew.ps1") " -Check", Root, "Hide")
    Check(code = 0, "WhatsNew.generated.ahk is out of date. Run tools\Build-WhatsNew.ps1")
    newest := ReadChangelog()[1]
    heading := "## " newest.version " - " newest.date "`n"
    Check(SubStr(WhatsNewSource(), 1, StrLen(heading)) = heading, "WhatsNewSource() does not start with " heading)
}

TestRecovery() {
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    DirCreate(tmp "\rec")
    DirCreate(tmp "\appdata")
    oldAppData := EnvGet("LOCALAPPDATA")
    try {
        ; 44-byte header with zero sizes, then 10 bytes: recovery keeps 8 bytes (whole frames).
        f := FileOpen(tmp "\rec\a.partial.wav", "w")
        f.RawWrite(Buffer(54, 0))
        f.Close()
        ; Too small to hold a header: must be left as it is.
        FileAppend("x", tmp "\rec\b.partial.wav")
        EnvSet("LOCALAPPDATA", tmp "\appdata")
        code := RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Recover -Output " Q(tmp "\rec"), , "Hide")
        Check(code = 0, "Recover exited with " code)
        fixed := tmp "\rec\a - Recovered incomplete.wav"
        Check(FileExist(fixed), "Recovered file was not created")
        Check(!FileExist(tmp "\rec\a.partial.wav"), "Partial file was not renamed")
        Check(FileExist(tmp "\rec\b.partial.wav"), "Unrecoverable original was removed")
        f := FileOpen(fixed, "r")
        size := f.Length, f.Pos := 4, riff := f.ReadUInt(), f.Pos := 40, data := f.ReadUInt()
        f.Close()
        Check(size = 52 && riff = 44 && data = 8, Format("Header wrong: size {} riff {} data {}", size, riff, data))
        ; #21: the log says what recovery did with each file.
        logFile := tmp "\appdata\MeetingRecorder\MeetingRecorder.log"
        log := FileExist(logFile) ? FileRead(logFile, "UTF-8") : "(no log)"
        Check(RegExMatch(log, "m)^\S+ \S+ \[backend\] Recovered a\.partial\.wav as a - Recovered incomplete\.wav$"), "Log does not say a was recovered:`n" log)
        Check(RegExMatch(log, "m)^\S+ \S+ \[backend\] Could not recover b\.partial\.wav, so it is kept as it is: "), "Log does not say b was kept:`n" log)
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        try DirDelete(tmp, true)
    }
}

; Bug #4: setup looked for netstandard.dll in a Facades folder that .NET 4.7.1+ does not have,
; so the panel said "Install or repair .NET Framework 4.8" on PCs that had it.
; Also #4: once status.ini existed (after "Downloading..."), every later status write failed,
; so a first setup stayed at Installing. The status file starts out existing to cover that.
; Uses a temp LOCALAPPDATA that is kept between runs, so NAudio is downloaded only once.
TestBackendSetup() {
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    status := A_Temp "\MeetingRecorder-tests\status-" A_TickCount ".ini"
    DirCreate(appData)
    FileAppend("[Capture]`r`nState=Installing`r`nDetail=Downloading`r`n", status, "UTF-16")
    oldAppData := EnvGet("LOCALAPPDATA")
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup -Status " Q(status), , "Hide")
        state := IniRead(status, "Capture", "State", "(no status)")
        detail := IniRead(status, "Capture", "Detail", "")
        Check(state = "Ready", "Panel would show " state ": " detail)
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        try FileDelete(status)
    }
}

; Bug #13: Others was recorded only from the Windows default communication output. Teams played
; the call on the laptop speakers while that default was a headset, so Others was silent for a
; whole meeting. Records while a quiet tone plays on each active output device in turn; Others
; must hear it every time. Fails for the right reason only with two or more output devices.
TestOthersFromAnySpeaker() {
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    deps := appData "\MeetingRecorder\backend-2.2.1"
    tmp := A_Temp "\MeetingRecorder-tests\speakers-" A_TickCount
    DirCreate(tmp)
    oldAppData := EnvGet("LOCALAPPDATA")
    pid := 0
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup", , "Hide")
        list := RunOut(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps))
        speakers := []
        loop parse Trim(list, "`r`n"), "`n", "`r"
            if RegExMatch(A_LoopField, "^(\S+)`t(.+)$", &m)
                speakers.Push({id: m[1], name: m[2]})
        Check(speakers.Length, "No output devices found:`n" list)
        for s in speakers {
            status := tmp "\status" A_Index ".ini", stop := tmp "\stop" A_Index ".signal"
            wav := tmp "\rec" A_Index ".partial.wav"
            Run(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Record -Output " Q(wav) " -Status " Q(status)
                . " -Stop " Q(stop) " -ParentId " DllCall("GetCurrentProcessId"), , "Hide", &pid)
            state := WaitState(status, "Recording", 30000)
            Check(state = "Recording", s.name ": recording did not start: " state " " IniRead(status, "Capture", "Detail", ""))
            ; #24: while it records, the engine says how loud Others and Me are, for the panel's bars.
            Run(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps) " -Device " Q(s.id) " -Seconds 2 -Ended " Q(tmp "\ended" A_Index ".txt"), , "Hide", &tone)
            ; The bar lagged behind the sound: it must fall back soon after the tone ends. The engine's
            ; worst case is about 150 ms (50 ms loopback chunks, levels written every 50 ms), and this
            ; loop and A_TickCount add up to ~16 ms each, so 200 ms still catches a real lag.
            loudest := -1, levels := "", ended := 0, fell := 0, endedFile := tmp "\ended" A_Index ".txt"
            start := A_TickCount
            while !fell && A_TickCount - start < 15000 && (ProcessExist(tone) || !ended || A_TickCount - ended <= 2000) {
                if !ended && FileExist(endedFile)
                    try ended := Integer(FileRead(endedFile))
                try levels := FileRead(status ".levels")
                if RegExMatch(levels, "^\s*(\d+)\s+(\d+)$", &m) && m[1] <= 100 && m[2] <= 100 {
                    loudest := Max(loudest, m[1])
                    if ended && m[1] < 20
                        fell := A_TickCount
                }
                Sleep(10)
            }
            Check(loudest >= 40, s.name ": the Others level was " loudest " while a tone played (last read '" levels "'), expected 40 or more of 100")
            Check(ended, s.name ": the tone did not say when it ended")
            Check(fell && fell - ended <= 200, s.name ": the Others level took " (fell ? fell - ended " ms" : "over 2 s") " to fall after the tone ended, expected 200 ms or less")
            ProcessWaitClose(tone, 5)
            FileAppend("", stop)
            state := WaitState(status, "Saved", 15000)
            Check(state = "Saved", s.name ": recording was not saved: " state " " IniRead(status, "Capture", "Detail", ""))
            peak := ChannelPeak(StrReplace(wav, ".partial.wav", ".wav"), 0)
            Check(peak > 1000, "Others was silent (peak " peak ") while " s.name " played a tone")
            Check(!FileExist(status ".levels"), "The levels are left behind after the recording ended")
        }
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        if pid && ProcessExist(pid)
            ProcessClose(pid)
        try DirDelete(tmp, true)
    }
}

; #24: the user could not see that both sides were being recorded. While recording, the panel shows
; a labelled bar for Others above one for Me, under the name and above the buttons. When it is not
; recording the bars go away and the buttons move back up.
TestPanelLevels() {
    p := MakePanel()
    try {
        p["Action"].GetPos(, &idleY)
        SetPanelName(p, true, "Budget")
        cases := [["62 5", 62, 5], ["", 0, 0], ["garbage", 0, 0], ["100 0", 100, 0]]
        for c in cases {
            SetPanelLevels(p, true, c[1])
            for name in ["OthersLabel", "Others", "MeLabel", "Me"]
                Check(p[name].Visible, "'" c[1] "': " name " is not on the panel while recording")
            ; #33: the labels say where each side comes from, so nobody has to guess.
            Check(p["OthersLabel"].Text = "Others " Chr(0xB7) " your speakers" && p["MeLabel"].Text = "Me " Chr(0xB7) " your microphone"
                , "The bars are labelled '" p["OthersLabel"].Text "' and '" p["MeLabel"].Text "'")
            Check(p["Others"].Value = c[2] && p["Me"].Value = c[3], "'" c[1] "' shows Others " p["Others"].Value " and Me " p["Me"].Value ", expected " c[2] " and " c[3])
        }
        p["Name"].GetPos(, &nameY, , &nameH)
        p["Others"].GetPos(, &othersY, , &othersH)
        p["OthersLabel"].GetPos(&labelX, &labelY, &labelW, &labelH)
        p["Others"].GetPos(&barX)
        p["Me"].GetPos(, &meY, , &meH)
        p["Action"].GetPos(, &actionY)
        Check(nameY + nameH <= othersY && othersY + othersH <= meY && meY + meH < actionY,
            "The bars must sit under the name, Others above Me, above the buttons")
        Check(labelX + labelW <= barX && Abs((labelY + labelH / 2) - (othersY + othersH / 2)) <= 3,
            "The Others label must be left of its bar, on the same line")
        SetPanelName(p, false, "")
        SetPanelLevels(p, false, "")
        for name in ["OthersLabel", "Others", "MeLabel", "Me"]
            Check(!p[name].Visible, name " stays on the panel when it is not recording")
        p["Action"].GetPos(, &y)
        Check(y = idleY, "The buttons did not move back up after recording (" y ", was " idleY ")")
    } finally p.Destroy()
}

; #14: Windows moved its default microphone to a Bluetooth headset when it connected, so Me was
; recorded from the headset while Teams used the Sennheiser. Settings must offer every connected
; microphone, keep a choice that is not connected just now, and show a level bar.
TestMicSettings() {
    mics := [{id: "", name: "Windows default (Headset (Sudio C8))"}, {id: "{s}", name: "Sennheiser Profile"},
        {id: "{m}", name: "Microphone Array (Intel)"}]
    cases := [
        ; stored id, stored name, what the dropdown shows, the items, what Save keeps
        ["{s}", "Sennheiser Profile", "Sennheiser Profile", 3, "{s}"],
        ["", "", "Windows default (Headset (Sudio C8))", 3, ""],
        ["{gone}", "Poly headset", "Poly headset (not connected)", 4, "{gone}"],
    ]
    for c in cases {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, mics, c[1], c[2])
        try {
            items := ControlGetItems(g["Microphone"])
            Check(items.Length = c[4], "Microphone list for '" c[1] "' has " items.Length " items, expected " c[4])
            Check(items[1] = mics[1].name && items[-1] = mics[3].name, "Microphone list must start with Windows default and list each microphone")
            Check(g["Microphone"].Text = c[3], "Microphone shows '" g["Microphone"].Text "', expected '" c[3] "'")
            Check(g["Level"].Type = "Progress", "No level bar under the microphone")
            Check(MicChoice(g).id = c[5], "Save would keep '" MicChoice(g).id "', expected '" c[5] "'")
            if c[1] = "{gone}"
                Check(MicChoice(g).name = "Poly headset", "A microphone that is not connected must keep its own name")
            g["Microphone"].Value := items.Length
            Check(MicChoice(g).id = "{m}", "Picking the last microphone must save it")
            ; All microphones were muted in Windows and the bar just stayed still: say so.
            ShowLevel(g, 0.5, false)
            Check(g["Level"].Value = 50 && g["LevelHint"].Text = "Talk to test it", "Level 0.5 must fill half the bar, got " g["Level"].Value " '" g["LevelHint"].Text "'")
            ShowLevel(g, 0, true)
            Check(g["Level"].Value = 0 && g["LevelHint"].Text = "Muted in Windows", "A muted microphone must say 'Muted in Windows', got '" g["LevelHint"].Text "'")
        } finally g.Destroy()
    }
    real := MicList()
    Check(real.Length >= 1 && real[1].id = "" && RegExMatch(real[1].name, "^Windows default \(.+\)$"), "MicList must start with 'Windows default (<name>)'")
    for m in real {
        if A_Index > 1
            Check(InStr(m.id, "{0.0.1.") = 1 && m.name != "", "Not a microphone: '" m.id "' '" m.name "'")
        meter := MicMeterOpen(m.id)
        try {
            Sleep(100)
            peak := MicMeterPeak(meter)
            Check(peak >= 0 && peak <= 1, m.name ": level must be 0 to 1, got " peak)
            muted := MicMuted(meter)
            Check(muted == 0 || muted == 1, m.name ": muted must be true or false, got '" muted "'")
        } finally MicMeterClose(meter)
    }
}

; #36: when recording from every speaker picked up the wrong one, there was no way to choose.
; Settings offers Others · your speakers above Me · your microphone, the same way: all speakers by
; default, each one by name, a stored one that is not connected kept, and a bar to test it.
TestSpeakerSettings() {
    all := "All speakers and headsets"
    spk := [{id: "", name: all}, {id: "{r1}", name: "Speakers (Realtek)"}, {id: "{r2}", name: "Headset (Jabra)"}]
    cases := [
        ; stored id, stored name, what the dropdown shows, the items, what Save keeps
        ["", "", all, 3, ""],
        ["{r2}", "Headset (Jabra)", "Headset (Jabra)", 3, "{r2}"],
        ["{gone}", "Dock speakers", "Dock speakers (not connected)", 4, "{gone}"],
    ]
    for c in cases {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, "", "", "", "", true, false, spk, c[1], c[2])
        try {
            Check(g["SpeakersLabel"].Text = "Others " Chr(0xB7) " your speakers" && g["MicrophoneLabel"].Text = "Me " Chr(0xB7) " your microphone"
                , "Settings labels were '" g["SpeakersLabel"].Text "' and '" g["MicrophoneLabel"].Text "'")
            g["Speakers"].GetPos(, &sy), g["Microphone"].GetPos(, &my)
            Check(sy < my, "Others · your speakers must come above Me · your microphone, like on the panel")
            items := ControlGetItems(g["Speakers"])
            Check(items.Length = c[4] && items[1] = all && items[-1] = "Headset (Jabra)", "Speakers list for '" c[1] "' was: " Join(items))
            Check(g["Speakers"].Text = c[3], "Speakers shows '" g["Speakers"].Text "', expected '" c[3] "'")
            Check(SpeakerChoice(g).id = c[5], "Save would keep '" SpeakerChoice(g).id "', expected '" c[5] "'")
            if c[1] = "{gone}"
                Check(SpeakerChoice(g).name = "Dock speakers", "Speakers that are not connected must keep their own name")
            ShowLevel(g, 0.5, false, "SpeakerLevel", "Play a sound to test it")
            Check(g["SpeakerLevel"].Value = 50 && g["SpeakerLevelHint"].Text = "Play a sound to test it", "Speaker level 0.5 showed " g["SpeakerLevel"].Value " '" g["SpeakerLevelHint"].Text "'")
            ShowLevel(g, 0, true, "SpeakerLevel", "Play a sound to test it")
            Check(g["SpeakerLevelHint"].Text = "Muted in Windows", "Muted speakers must say so, got '" g["SpeakerLevelHint"].Text "'")
        } finally g.Destroy()
    }
    real := SpeakerList()
    Check(real.Length >= 1 && real[1].id = "" && real[1].name = all, "SpeakerList must start with '" all "'")
    for m in real {
        if A_Index > 1
            Check(InStr(m.id, "{0.0.0.") = 1 && m.name != "", "Not a speaker: '" m.id "' '" m.name "'")
        meter := MicMeterOpen(m.id, 0)
        try {
            peak := MicMeterPeak(meter)
            Check(peak >= 0 && peak <= 1, m.name ": level must be 0 to 1, got " peak)
        } finally MicMeterClose(meter)
    }
}

; #36: with speakers chosen, Others is recorded from them only: a tone on another speaker stays
; out. When the chosen speakers are not connected, every speaker is recorded, as before. Needs two
; output devices; with one it checks only the fallback.
TestChosenSpeakers() {
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    deps := appData "\MeetingRecorder\backend-2.2.1"
    tmp := A_Temp "\MeetingRecorder-tests\chosen-" A_TickCount
    DirCreate(tmp)
    oldAppData := EnvGet("LOCALAPPDATA")
    pid := 0
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup", , "Hide")
        list := RunOut(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps))
        speakers := []
        loop parse Trim(list, "`r`n"), "`n", "`r"
            if RegExMatch(A_LoopField, "^(\S+)`t(.+)$", &m)
                speakers.Push({id: m[1], name: m[2]})
        Check(speakers.Length, "No output devices found:`n" list)
        ; chosen speakers, where the tone plays, whether Others must hear it
        cases := [["{0.0.0.00000000}.{not-connected}", speakers[1], true]]
        if speakers.Length >= 2
            cases.Push([speakers[1].id, speakers[1], true], [speakers[1].id, speakers[2], false])
        for c in cases {
            status := tmp "\status" A_Index ".ini", stop := tmp "\stop" A_Index ".signal"
            wav := tmp "\rec" A_Index ".partial.wav"
            Run(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Record -Output " Q(wav) " -Status " Q(status)
                . " -Stop " Q(stop) " -ParentId " DllCall("GetCurrentProcessId") " -Speakers " Q(c[1]), , "Hide", &pid)
            state := WaitState(status, "Recording", 30000)
            Check(state = "Recording", "Speakers '" c[1] "': recording did not start: " state " " IniRead(status, "Capture", "Detail", ""))
            RunWait(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps) " -Device " Q(c[2].id) " -Seconds 2", , "Hide")
            FileAppend("", stop)
            state := WaitState(status, "Saved", 15000)
            Check(state = "Saved", "Speakers '" c[1] "': recording was not saved: " state)
            peak := ChannelPeak(StrReplace(wav, ".partial.wav", ".wav"), 0)
            if c[3]
                Check(peak > 1000, "Others was silent (peak " peak ") with speakers '" c[1] "' while " c[2].name " played a tone")
            else Check(peak < 300, "Others heard " c[2].name " (peak " peak ") though only '" c[1] "' was chosen")
        }
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        if pid && ProcessExist(pid)
            ProcessClose(pid)
        try DirDelete(tmp, true)
    }
}

; #38: others were not told that the meeting was recorded, which in some countries needs their
; consent. While recording, a link under the hint copies a short notice for the meeting chat and
; then says to paste it. Nothing is copied before the click, so the user's own clipboard is kept.
TestTellOthers() {
    Check(TellNotice() = "I'm recording this meeting on my PC for my own notes. Nothing is uploaded or shared with external services as I only use local AI for transcription. Tell me if you'd rather I didn't."
        , "The notice was: " TellNotice())
    Check(TellText(false) = "<a>Tell the others</a>", "Before the click: " TellText(false))
    Check(TellText(true) = "Copied. Paste it in the meeting chat (Ctrl+V).", "After the click: " TellText(true))
    p := MakePanel()
    try {
        Check(!p["Tell"].Visible, "Tell the others must not show before recording")
        SetPanelName(p, true, "Budget")
        SetPanelTell(p, true)
        Check(p["Tell"].Visible && p["Tell"].Text = TellText(false), "While recording the link must show: '" p["Tell"].Text "'")
        p["Hint"].GetPos(, &hintY, , &hintH), p["Tell"].GetPos(, &tellY, , &tellH), p["Name"].GetPos(, &nameY)
        Check(hintY + hintH <= tellY && tellY + tellH <= nameY, "Tell the others must sit under the hint, above the name")
        SetPanelTell(p, false)
        Check(!p["Tell"].Visible, "Tell the others stayed after recording")
    } finally p.Destroy()
}

; #39: sometimes only what you said and promised matters. The first start asks what to record,
; with Me and the others as the default; Settings keeps the choice and greys out the speakers it no
; longer uses; the panel says Others is not recorded; and the recording leaves the speakers out.
TestOnlyMe() {
    w := MakeWelcome("Ctrl + Alt + R")
    try {
        Check(w["Question"].Text = "What should it record?", "The welcome asked: " w["Question"].Text)
        Check(w["Both"].Text = "Me and the others" && w["OnlyMe"].Text = "Only me", "The welcome's buttons were '" w["Both"].Text "' and '" w["OnlyMe"].Text "'")
        Check(ControlGetStyle(w["Both"]) & 0x1, "Me and the others must be the default button")
        CheckLayout("Welcome", w)
    } finally w.Destroy()
    for c in [[false, "Me and the others", true], [true, "Only me", false]] {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, "", "", "", "", true, false, "", "", "", c[1])
        try {
            Check(Join(ControlGetItems(g["Record"])) = "Me and the others|Only me", "Record offered: " Join(ControlGetItems(g["Record"])))
            Check(g["Record"].Text = c[2] && RecordChoice(g) = c[1], "Stored " c[1] " shows '" g["Record"].Text "'")
            Check(g["Speakers"].Enabled = c[3], "The speakers must be " (c[3] ? "available" : "greyed out") " with " c[2])
            g["Record"].GetPos(, &recordY), g["Speakers"].GetPos(, &spkY)
            Check(recordY < spkY, "Record must come before the speakers it decides about")
        } finally g.Destroy()
    }
    p := MakePanel()
    try {
        SetPanelOnlyMe(p, true)
        SetPanelLevels(p, true, "62 40")
        Check(p["OthersLabel"].Visible && p["OthersLabel"].Text = "Others " Chr(0xB7) " not recorded", "Only me: the Others line was '" p["OthersLabel"].Text "'")
        Check(!p["Others"].Visible && p["Me"].Visible && p["Me"].Value = 40, "Only me: no Others bar, and the Me bar must move")
        SetPanelOnlyMe(p, false)
        SetPanelLevels(p, true, "62 40")
        Check(p["Others"].Visible && p["OthersLabel"].Text = "Others " Chr(0xB7) " your speakers", "Back to both: the Others bar must return")
    } finally p.Destroy()

    ; The recording itself: a tone on the speakers must stay out of it.
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    deps := appData "\MeetingRecorder\backend-2.2.1"
    tmp := A_Temp "\MeetingRecorder-tests\onlyme-" A_TickCount
    DirCreate(tmp)
    oldAppData := EnvGet("LOCALAPPDATA")
    pid := 0
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup", , "Hide")
        list := RunOut(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps))
        Check(RegExMatch(list, "m)^(\S+)`t", &m), "No output devices found:`n" list)
        status := tmp "\status.ini", stop := tmp "\stop.signal", wav := tmp "\rec.partial.wav"
        Run(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Record -Output " Q(wav) " -Status " Q(status)
            . " -Stop " Q(stop) " -ParentId " DllCall("GetCurrentProcessId") " -OnlyMe", , "Hide", &pid)
        state := WaitState(status, "Recording", 30000)
        Check(state = "Recording", "Only me: recording did not start: " state " " IniRead(status, "Capture", "Detail", ""))
        RunWait(PowerShell() " -File " Q(Root "\tests\Play-Tone.ps1") " -Deps " Q(deps) " -Device " Q(m[1]) " -Seconds 2", , "Hide")
        FileAppend("", stop)
        state := WaitState(status, "Saved", 15000)
        Check(state = "Saved", "Only me: recording was not saved: " state " " IniRead(status, "Capture", "Detail", ""))
        peak := ChannelPeak(StrReplace(wav, ".partial.wav", ".wav"), 0)
        Check(peak = 0, "Only me: Others must be silence, but a tone on the speakers reached it (peak " peak ")")
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        if pid && ProcessExist(pid)
            ProcessClose(pid)
        try DirDelete(tmp, true)
    }
}
TestOnlyMeTranscript() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    out := RunOut(Q(py) " -I " Q(Root "\tests\OnlyMeTest.py") " " Q(Root))
    Check(Trim(out, " `r`n") = "done", Trim(out, " `r`n"))
}

; #15: large-v3 was slow and ran out of memory; turbo was twice as fast and missed fewer words.
; Fast (turbo) is the default; Accurate (large-v3) stays for meetings in other languages.
; #26: Settings said Accurate takes "about twice as long"; on this PC it took 4 to 6 times the
; meeting's length, and Fast about 3 times. Each choice says how long it takes, while you pick.
TestModelSettings() {
    ; #37: Fast and Accurate made people think about models. They know the language of their
    ; meetings, so Settings asks that, and still says how long each takes.
    fast := "English - about 3 times as long as the meeting", accurate := "Another language - about 5 times as long"
    cases := [["", fast, "large-v3-turbo"], ["large-v3-turbo", fast, "large-v3-turbo"], ["large-v3", accurate, "large-v3"]]
    for c in cases {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, "", "", "", c[1])
        try {
            items := ControlGetItems(g["Model"])
            Check(items.Length = 2 && items[1] = fast && items[2] = accurate, "Meetings are mostly in must offer English, then Another language: " Join(items))
            Check(g["ModelLabel"].Text = "Meetings are mostly in", "The language label said '" g["ModelLabel"].Text "'")
            Check(g["Model"].Text = c[2], "Stored '" c[1] "' shows '" g["Model"].Text "', expected '" c[2] "'")
            Check(ModelChoice(g) = c[3], "Save would keep '" ModelChoice(g) "', expected '" c[3] "'")
        } finally g.Destroy()
    }
    cmd := TranscribeCommand("py.exe", "C:\App", "C:\Rec\a.wav", "s.ini", "t.tsv", "Budget.", "large-v3")
    Check(SubStr(cmd, -11) = ' "large-v3"', "The model must be the last argument: " cmd)
    cmd := TranscribeCommand("py.exe", "C:\App", "C:\Rec\a.wav", "s.ini", "t.tsv")
    Check(SubStr(cmd, -17) = ' "large-v3-turbo"', "Without a choice, Transcribe must use turbo: " cmd)
}

; #30: Open log file and Repair audio backend crowded the tray menu. They are in Settings, under
; "If something goes wrong", above Save. Repair cannot run while recording, so it is greyed out then.
TestSettingsTroubleshooting() {
    for busy in [false, true] {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, "", "", "", "", true, busy)
        try {
            Check(g["Trouble"].Text = "If something goes wrong", "The heading was '" g["Trouble"].Text "'")
            Check(g["Log"].Type = "Button" && g["Log"].Text = "Open log file" && g["Log"].Enabled, "Open log file must be a button that works")
            Check(g["Repair"].Type = "Button" && g["Repair"].Text = "Repair audio backend", "Repair audio backend must be a button")
            Check(g["Repair"].Enabled = !busy, "Repair must be " (busy ? "greyed out while recording" : "available when not recording"))
            ; #37: Restart moved here from the tray menu. A running recording is saved first.
            Check(g["Restart"].Type = "Button" && g["Restart"].Text = "Restart the app", "Restart the app must be a button here")
            ; #37: what the app does by itself is grouped under one heading.
            g["Auto"].GetPos(, &autoY), g["Startup"].GetPos(, &startY), g["Detect"].GetPos(, &detectY)
            Check(g["Auto"].Text = "Automatic" && autoY < startY && startY < detectY, "Start with Windows and Teams must be under Automatic")
            g["Log"].GetPos(, &logY), g["Save"].GetPos(, &saveY), g["Model"].GetPos(, &modelY)
            Check(modelY < logY && logY < saveY, "The two buttons must be at the bottom, above Save")
        } finally g.Destroy()
    }
}

; #20: the app did not start with Windows: it had no such choice and nothing started it.
; Settings shows Start with Windows, checked unless turned off; the app keeps a shortcut to this
; script in the Startup folder, moves it with the script, and removes it when turned off.
TestStartWithWindows() {
    src := FileRead(Root "\MeetingRecorder.ahk", "UTF-8")
    Check(RegExMatch(src, 'm)^StartupOn := IniRead\(Config, "Settings", "Startup", 1\) = 1\s*$'), "Start with Windows must be on unless settings.ini says Startup=0")
    for on in [true, false] {
        g := MakeSettings("C:\Rec", "^!r", true, true, false, "", "", "", "", on)
        try Check(g["Startup"].Type = "CheckBox" && g["Startup"].Text = "Start with Windows" && g["Startup"].Value = on, "Settings must show 'Start with Windows' " (on ? "checked" : "unchecked"))
        finally g.Destroy()
    }
    dir := A_Temp "\MeetingRecorder-tests\startup-" A_TickCount
    DirCreate(dir)
    link := dir "\Meeting Recorder.lnk", script := Root "\MeetingRecorder.ahk"
    try {
        Check(SetStartWithWindows(true, link, script) != "" && FileExist(link), "Turning it on must add the shortcut")
        FileGetShortcut(link, &target, &workDir, &args)
        Check(target = A_AhkPath && args = Q(script) && workDir = Root, "Shortcut must start this script: " target " " args " in " workDir)
        Check(SetStartWithWindows(true, link, script) = "", "A shortcut that is right must be left as it is")
        moved := dir "\Moved\MeetingRecorder.ahk"
        SetStartWithWindows(true, link, moved)
        FileGetShortcut(link, , , &args)
        Check(args = Q(moved), "Shortcut must follow the script when it moves: " args)
        Check(SetStartWithWindows(false, link, moved) != "" && !FileExist(link), "Turning it off must remove the shortcut")
        Check(SetStartWithWindows(false, link, moved) = "", "Off twice must change nothing")
    } finally {
        try DirDelete(dir, true)
    }
}

TestMicRecording() {
    real := MicList()
    RegExMatch(real[1].name, "^Windows default \((.+)\)$", &d)
    cases := [["{0.0.1.00000000}.{00000000-0000-0000-0000-000000000000}", d[1]]]
    if real.Length >= 2
        cases.Push([real[-1].id, real[-1].name])
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    tmp := A_Temp "\MeetingRecorder-tests\mic-" A_TickCount
    DirCreate(tmp)
    oldAppData := EnvGet("LOCALAPPDATA")
    pid := 0
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup", , "Hide")
        for c in cases {
            status := tmp "\status" A_Index ".ini", stop := tmp "\stop" A_Index ".signal"
            Run(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Record -Output " Q(tmp "\rec" A_Index ".partial.wav") " -Status " Q(status)
                . " -Stop " Q(stop) " -ParentId " DllCall("GetCurrentProcessId") " -Microphone " Q(c[1]), , "Hide", &pid)
            state := WaitState(status, "Recording", 30000)
            detail := IniRead(status, "Capture", "Detail", "")
            Check(state = "Recording", "Microphone '" c[2] "': recording did not start: " state " " detail)
            Check(InStr(detail, c[2] " / ") = 1, "Expected recording from '" c[2] "', got '" detail "'")
            Sleep(1000)
            FileAppend("", stop)
            state := WaitState(status, "Saved", 15000)
            Check(state = "Saved", "Microphone '" c[2] "': recording was not saved: " state " " IniRead(status, "Capture", "Detail", ""))
        }
        ; #21: the log beside status.ini tells the recording's story, from the backend and the engine.
        logFile := tmp "\MeetingRecorder.log"
        log := FileExist(logFile) ? FileRead(logFile, "UTF-8") : "(no log)"
        Check(RegExMatch(log, "m)^\S+ \S+ \[backend\] Record .*rec1\.partial\.wav"), "Log has no backend Record line:`n" log)
        Check(InStr(log, "[capture] Recording: " cases[1][2] " / "), "Log does not name the microphone recorded:`n" log)
        Check(RegExMatch(log, "m)^\S+ \S+ \[capture\] Saved: .*rec1\.wav$"), "Log does not say the recording was saved:`n" log)
    } finally {
        EnvSet("LOCALAPPDATA", oldAppData)
        if pid && ProcessExist(pid)
            ProcessClose(pid)
        try DirDelete(tmp, true)
    }
}

; Bug #22: a call recording ended after 75 minutes with "Output buffer: Buffer full". The speaker's
; clock ran a little faster than the PC's, the 10-second buffer filled up and the error ended the
; recording. Drift must never end a recording: the buffer stays in step by leaving out a little
; audio, and a PC too busy to read loses only what did not fit.
TestDriftKeepsRecording() {
    appData := A_Temp "\MeetingRecorder-tests\appdata"
    oldAppData := EnvGet("LOCALAPPDATA")
    try {
        EnvSet("LOCALAPPDATA", appData)
        RunWait(PowerShell() " -File " Q(Root "\Backend.ps1") " -Mode Setup", , "Hide")
    } finally EnvSet("LOCALAPPDATA", oldAppData)
    out := RunOut(PowerShell() " -File " Q(Root "\tests\Feed-Drift.ps1") " -Deps " Q(appData "\MeetingRecorder\backend-2.2.1"))
    Check(RegExMatch(out, "m)^fast-hour error=(.*) dropped=(\S+) lost=(\S+) lag=(\S+)", &f), "No result for a fast speaker:`n" out)
    Check(f[1] = "none", "A speaker 0.3% fast for an hour ended the recording: " f[1])
    Check(f[3] = 0, "A fast speaker lost " f[3] " s of audio that did not fit; it must be kept in step instead")
    Check(f[2] >= 9.5 && f[2] <= 11, "0.3% fast for an hour must leave out about 10.8 s spread over the hour, left out " f[2] " s")
    Check(f[4] <= 1.5, "Others must stay within 1.5 s of the PC clock, lags " f[4] " s")
    Check(RegExMatch(out, "m)^stalled error=(.*) dropped=(\S+) lost=(\S+)", &s), "No result for a busy PC:`n" out)
    Check(s[1] = "none", "A PC too busy to read ended the recording: " s[1])
    Check(s[3] >= 30, "100 s fed into a buffer that holds 60 s must count the rest as lost, counted " s[3] " s")
}

WaitState(status, want, ms) {
    start := A_TickCount, state := "(no status)"
    while A_TickCount - start < ms {
        try state := IniRead(status, "Capture", "State", "(no status)")
        if state = want || state = "Error"
            break
        Sleep(200)
    }
    return state
}

; Highest absolute sample on one channel (0 = left = Others, 1 = right = Me) of a 16-bit stereo WAV.
ChannelPeak(file, channel) {
    data := FileRead(file, "RAW")
    peak := 0
    loop (data.Size - 44) // 4 {
        v := Abs(NumGet(data, 44 + (A_Index - 1) * 4 + channel * 2, "Short"))
        if v > peak
            peak := v
    }
    return peak
}

RunOut(cmd) {
    out := A_Temp "\MeetingRecorder-tests\out-" A_TickCount ".txt"
    RunWait(A_ComSpec ' /c "' cmd ' > ' Q(out) ' 2>&1"', , "Hide")
    text := FileRead(out, "UTF-8")
    FileDelete(out)
    return text
}

; Windows notes microphone use per app; LastUsedTimeStop = 0 means the app is using it now.
; Uses a temp registry key instead of the real ConsentStore.
TestTeamsDetection() {
    base := "HKCU\Software\MeetingRecorder-tests\microphone"
    newTeams := base "\MSTeams_8wekyb3d8bbwe"
    try {
        Check(!TeamsCallActive(base), "No Teams key, but a call was reported")
        SetMic(newTeams, 134389553262391587, 134389563469946077)
        Check(!TeamsCallActive(base), "New Teams finished its call, but a call was reported")
        SetMic(newTeams, 134389553262391587, 0)
        Check(TeamsCallActive(base), "New Teams is using the microphone, but no call was found")
        SetMic(newTeams, 1, 2)
        SetMic(base "\NonPackaged\C:#Program Files#Zoom#bin#Zoom.exe", 1, 0)
        Check(!TeamsCallActive(base), "Another app using the microphone counted as a Teams call")
        SetMic(base "\NonPackaged\C:#Users#x#AppData#Local#Microsoft#Teams#current#Teams.exe", 1, 0)
        Check(TeamsCallActive(base), "Classic Teams is using the microphone, but no call was found")
    } finally {
        RunWait(A_ComSpec ' /c reg delete "HKCU\Software\MeetingRecorder-tests" /f', , "Hide")
    }
}

; #17: the offer was easy to miss, and the start of the call was lost. A Teams call now starts a
; recording at once. While the call is on, the panel offers Discard; no answer keeps it. Discard
; moves only that file to the Recycle Bin. #37: one button at a time: Keep recording did what doing
; nothing did, and Settings does nothing for a recording already running, so both went.
TestCallRecordsAtOnce() {
    Check(CallAction(true, "Manual only") = "Start", "A Teams call started while ready, but recording did not start")
    for state in ["Recording", "Starting", "Saving", "Installing", "Attention required"]
        Check(CallAction(true, state) = "", "A Teams call started while " state ", but the app acted on it")
    for state in ["Recording", "Starting"]
        Check(CallAction(false, state) = "Ended", "The call ended while " state ", but the panel was not told")
    Check(CallAction(false, "Manual only") = "", "The call ended while ready, but the app acted on it")

    S(v) => v.status " / " v.hint " / [" v.action "] [" v.other "]"
    ; #25: the meeting name moved to its own line with Rename, so the hint no longer repeats it.
    v := RecordingLines("00:00:12", "Ctrl + Alt + R", "Started", "Weekly sync")
    Check(S(v) = "Recording  00:00:12 / Started for the Teams call / [Stop] [Discard]", "Started for a call: " S(v))
    v := RecordingLines("00:05:00", "Ctrl + Alt + R", "", "Weekly sync")
    Check(S(v) = "Recording  00:05:00 / Stop: Ctrl + Alt + R / [Stop] []", "Manual: " S(v))
    ; The call ended without an answer: kept, and Discard is gone.
    v := RecordingLines("01:00:00", "Ctrl + Alt + R", "Ended", "Weekly sync")
    Check(S(v) = "Recording  01:00:00 / The Teams call ended. Stop to save. / [Stop] []", "Call ended: " S(v))

    dir := A_Temp "\MeetingRecorder-discard-" A_TickCount
    DirCreate(dir)
    try {
        wav := dir "\2026-11-16 100000 - Weekly sync - 0A1B2C3D.wav"
        other := dir "\2026-11-16 090000 - Recording - 11111111.wav"
        FileAppend("call", wav), FileAppend("keep", other)
        Check(DiscardRecording(wav), "Discard said it failed")
        Check(!FileExist(wav), "Discarded recording is still in the folder")
        Check(FileExist(other), "Discard removed another recording")
        Check(!DiscardRecording(dir "\missing.wav"), "Discard of a missing file said it worked")
    } finally {
        DirDelete(dir, true)
    }
}

; #22: a call recording stopped early (Buffer full) and the rest of the call was not recorded.
; When a recording stops by itself during a Teams call, a new one starts at once and the panel
; says so. Not when you stopped or discarded it, or when no call is on.
TestCallRestartsAfterEarlyStop() {
    for c in [["Recording", true, false, true], ["Starting", true, false, true], ["Saving", true, false, false]
        , ["Recording", false, false, false], ["Recording", true, true, false]]
        Check(StartAgain(c[1], c[2], c[3]) = c[4], "Stopped early while " c[1] (c[2] ? ", in a call" : ", no call")
            . (c[3] ? ", discarding" : "") ": start again must be " (c[4] ? "yes" : "no"))
    v := RecordingLines("00:00:04", "Ctrl + Alt + R", "Again", "Weekly sync")
    Check(v.status " / " v.hint " / [" v.action "] [" v.other "]" = "Recording  00:00:04 / Started again: the last part stopped early / [Stop] []"
        , "Started again: " v.status " / " v.hint " / [" v.action "] [" v.other "]")
}

; #40: a long session stopped by itself with no warning, and its end was lost. Half an hour before
; the limit (4 hours, then 8, ...) the panel asks Keep going?; no answer stops it at the limit. A
; file holds 5 hours, so a session kept going past that carries on in a new part at once, but not
; when the user stopped it or the session reached its limit.
TestTimeLimit() {
    for c in [[0, 240, false, ""], [209, 240, false, ""], [210, 240, false, "warn"], [215, 240, true, ""]
        , [240, 240, true, "stop"], [240, 240, false, "stop"], [450, 480, false, "warn"], [300, 480, true, ""]]
        Check(LimitStep(c[1], c[2], c[3]) = c[4], Format("{} min of {}, warned {}: '{}', expected '{}'", c[1], c[2], c[3], LimitStep(c[1], c[2], c[3]), c[4]))
    Check(LimitText(240) = "Stops at 4:00. Keep going?" && LimitText(480) = "Stops at 8:00. Keep going?", "Warning was: " LimitText(240) " / " LimitText(480))
    S(v) => v.status " / " v.hint " / [" v.action "] [" v.other "]"
    v := RecordingLines("03:30:00", "Ctrl + Alt + R", "Limit", "Weekly sync", 240)
    Check(S(v) = "Recording  03:30:00 / Stops at 4:00. Keep going? / [Stop] [Keep going]", "Near the limit: " S(v))
    v := RecordingLines("05:00:02", "Ctrl + Alt + R", "Next", "Weekly sync", 480)
    Check(S(v) = "Recording  05:00:02 / Goes on in a new part: a file holds 5 hours / [Stop] []", "New part: " S(v))
    for c in [["Saved", "Recording", 300, 480, true], ["Saved", "Saving", 300, 480, false]
        , ["Saved", "Recording", 240, 240, false], ["Incomplete", "Recording", 300, 480, false]]
        Check(NextPart(c[1], c[2], c[3], c[4]) = c[5], Format("{} after {} at {} of {} min: new part must be {}", c[1], c[2], c[3], c[4], c[5] ? "yes" : "no"))
}

; #25: recordings are often ad hoc, or start before Outlook knows the meeting, so they were named
; "Recording", and the only fix was to stop and start again. Rename shows on the panel while
; recording and on the Recording saved window; a small window lets you type a name or pick one of
; today's meetings. The recording keeps its time and id, and its transcript and hint follow it.
TestRename() {
    dot := "  " Chr(0xB7) "  "
    Check(NameLine("Weekly review") = "Weekly review" dot "<a>Rename</a>", "Name line: " NameLine("Weekly review"))
    Check(NameLine("") = "Recording" dot "<a>Rename</a>", "Without a name the line must say Recording: " NameLine(""))
    long := NameLine("Weekly planning with the product team and the design group and more")
    Check(InStr(long, Chr(0x2026) dot "<a>Rename</a>") && StrLen(long) < 60, "A long name must be cut short with ...: " long)
    Check(NameLine("A <b> & C") = "A b C" dot "<a>Rename</a>", "Marks the link would show must go: " NameLine("A <b> & C"))
    Check(NoticeName("Weekly review", true) = "Weekly review" dot "<a>Rename</a>", "Recording saved window must offer Rename")
    Check(NoticeName("Weekly review", false) = "Weekly review", "While transcribing that recording, Rename must not show")

    meetings := [{subject: "Weekly review", allDay: false}, {subject: "Holiday", allDay: true}, {subject: "Weekly review", allDay: false}, {subject: "Budget", allDay: false}]
    g := MakeRename("Recording", meetings)
    try {
        items := ControlGetItems(g["NewName"])
        Check(g["NewName"].Type = "ComboBox" && items.Length = 2 && items[1] = "Weekly review" && items[2] = "Budget", "Rename must offer today's meetings once each, not all-day ones")
        Check(g["NewName"].Text = "Recording" && g["Save"].Text = "Save" && g["Cancel"].Text = "Cancel", "Rename window: '" g["NewName"].Text "' [" g["Save"].Text "] [" g["Cancel"].Text "]")
    } finally g.Destroy()

    dir := A_Temp "\MeetingRecorder-rename-" A_TickCount
    DirCreate(dir)
    try {
        ini := dir "\meetings.ini"
        wav := dir "\2026-11-30 092803 - Recording - D971ACB1.wav"
        for ext in ["wav", "txt", "srt"]
            FileAppend(ext, SubStr(wav, 1, -3) ext)
        new := RenameRecording(wav, "Q4: budget/plan", ini)
        Check(new = dir "\2026-11-30 092803 - Q4 budget plan - D971ACB1.wav", "Renamed to " new)
        Check(FileExist(new) && !FileExist(wav), "The recording was not moved to its new name")
        for ext in ["txt", "srt"]
            Check(FileRead(TranscriptPath(new, ext)) = ext && !FileExist(TranscriptPath(wav, ext)), "The ." ext " transcript did not follow the recording")
        Check(MeetingHint(ini, new) = "Q4: budget/plan.", "The transcript hint must use the new name, got '" MeetingHint(ini, new) "'")
        Check(RenameRecording(new, "Q4: budget/plan", ini) = new, "Renaming to the same name must change nothing")
        part := dir "\2026-11-30 104354 - Recording - 599AF129 - Incomplete.wav"
        FileAppend("x", part)
        Check(RenameRecording(part, "Sales", ini) = dir "\2026-11-30 104354 - Sales - 599AF129 - Incomplete.wav", "Incomplete must stay in the name")
        ; Never overwrite a recording.
        a := dir "\2026-11-30 110005 - A - B0456C31.wav", b := dir "\2026-11-30 110005 - B - B0456C31.wav"
        FileAppend("a", a), FileAppend("b", b)
        Check(RenameRecording(a, "B", ini) = "" && FileRead(a) = "a" && FileRead(b) = "b", "Renaming onto another recording must fail and keep both")
    } finally DirDelete(dir, true)
}

SetMic(key, start, stop) {
    for name, value in Map("LastUsedTimeStart", start, "LastUsedTimeStop", stop)
        RunWait(A_ComSpec ' /c reg add "' key '" /v ' name ' /t REG_QWORD /d ' value ' /f', , "Hide")
}

; The meeting that names the file: running now or starting within 10 minutes, not all-day,
; the one whose start is closest to now. No meeting or a bad title gives "Recording".
TestMeetingName() {
    now := "20261112100000"
    M(subject, start, end, allDay := false) => {subject: subject, start: "20261112" start "00", end: "20261112" end "00", allDay: allDay}
    cases := [
        [[], ""],
        [[M("Ended", "0900", "1000")], ""],
        [[M("Holiday", "0000", "2359", true)], ""],
        [[M("Later", "1015", "1100")], ""],
        [[M("Soon", "1008", "1030")], "Soon"],
        [[M("Long", "0930", "1130"), M("Weekly sync", "1005", "1030"), M("Ended", "0800", "0900")], "Weekly sync"],
    ]
    for c in cases {
        got := PickMeeting(c[1], now)
        Check(got = c[2], "Case " A_Index ": picked '" got "', expected '" c[2] "'")
    }
    ; #10: the attendees of the picked meeting come along, for the transcript hint.
    sync := M("Weekly sync", "1005", "1030"), sync.people := "Nordmann, Kari`; Ola Hansen"
    other := M("Long", "0930", "1130"), other.people := "Someone Else"
    PickMeeting([other, sync], now, &people)
    Check(people = "Nordmann, Kari`; Ola Hansen","Attendees of the picked meeting were '" people "'")
    PickMeeting([], now, &people)
    Check(people = "", "No meeting must give no attendees, got '" people "'")
    stamp := "2026-11-12 100212", id := "1a2b3c4d"
    names := [
        ["Weekly sync", "2026-11-12 100212 - Weekly sync - 1a2b3c4d.partial.wav"],
        ["", "2026-11-12 100212 - Recording - 1a2b3c4d.partial.wav"],
        ['Q4: "Plan" / review?', "2026-11-12 100212 - Q4 Plan review - 1a2b3c4d.partial.wav"],
        [" ... ", "2026-11-12 100212 - Recording - 1a2b3c4d.partial.wav"],
        [StrReplace(Format("{:70}", ""), " ", "a"), "2026-11-12 100212 - " StrReplace(Format("{:60}", ""), " ", "a") " - 1a2b3c4d.partial.wav"],
    ]
    for n in names {
        got := RecordingName("C:\Rec", n[1], stamp, id)
        Check(got = "C:\Rec\" n[2], "Title '" n[1] "' gave " got)
    }
}

; Outlook dates reach AHK as text in the user's date format. Make that text the same way COM does.
TestComDate() {
    for oaDate, stamp in Map(46338.4375, "20261112103000", 46338.0, "20261112000000", 46024.9999884259, "20260102235959") {
        DllCall("oleaut32\VarBstrFromDate", "Double", oaDate, "UInt", 0x400, "UInt", 0, "Ptr*", &bstr := 0)
        text := StrGet(bstr), DllCall("oleaut32\SysFreeString", "Ptr", bstr)
        Check(ComDateToStamp(text) = stamp, "'" text "' gave '" ComDateToStamp(text) "', expected " stamp)
    }
    Check(ComDateToStamp("not a date") = "", "Text that is not a date must give an empty result")
}

; Bug #6: the Recording saved window is always on top, so the Word handoff question opened
; behind it. Show a window like it, open a question, and check which one is in front.
; The T5 timeout closes the question even if the check cannot.
TestNoticeBoxOnTop() {
    title := "MeetingRecorder test question " A_TickCount
    notice := Gui("+AlwaysOnTop +ToolWindow +E0x08000000", "Recording saved")
    notice.AddText("w480 h300", "Recording saved")
    notice.Show("NoActivate")
    seen := {result: "No question appeared"}
    SetTimer(Inspect, -100)
    try NoticeBox("Continue to Word?", title, "YesNo T5")
    finally notice.Destroy()
    Check(seen.result = "", seen.result)

    Inspect() {
        if !box := WinWait(title " ahk_class #32770", , 3)
            return
        order := WinGetList()
        boxAt := noticeAt := 0
        for hwnd in order
            if hwnd = box
                boxAt := A_Index
            else if hwnd = notice.Hwnd
                noticeAt := A_Index
        seen.result := boxAt && noticeAt && boxAt < noticeAt ? "" : "The question opened behind the Recording saved window"
        ControlClick("Button2", box)
    }
}

; #7: the transcript reads as a conversation. The two channels come back one after the other;
; the text puts them in time order and joins lines in a row from the same person into one turn.
; The subtitles keep every line with its exact times.
TestTranscriptText() {
    S(start, end, speaker, text) => {start: start, end: end, speaker: speaker, text: text}
    ; As Transcribe.py returns them: all of Others first, then all of Me.
    segs := [
        S(0.5, 2.0, "Others", "Good morning."),
        S(2.2, 4.0, "Others", "Shall we start?"),
        S(3725.04, 3727.5, "Others", "Thanks, bye."),
        S(4.5, 6.0, "Me", "Yes, go ahead."),
    ]
    text := "[00:00:00] Others: Good morning. Shall we start?`r`n`r`n"
        . "[00:00:04] Me: Yes, go ahead.`r`n`r`n"
        . "[01:02:05] Others: Thanks, bye.`r`n"
    Check(TranscriptText(segs) = text, "Transcript text was:`n" TranscriptText(segs))
    srt := "1`r`n00:00:00,500 --> 00:00:02,000`r`nOthers: Good morning.`r`n`r`n"
        . "2`r`n00:00:02,200 --> 00:00:04,000`r`nOthers: Shall we start?`r`n`r`n"
        . "3`r`n00:00:04,500 --> 00:00:06,000`r`nMe: Yes, go ahead.`r`n`r`n"
        . "4`r`n01:02:05,040 --> 01:02:07,500`r`nOthers: Thanks, bye.`r`n"
    Check(SubtitleText(segs) = srt, "Subtitles were:`n" SubtitleText(segs))
    Check(TranscriptText([]) = "No speech was found in this recording.`r`n", "Silent recording gave: " TranscriptText([]))
    ; #10: a pause of 2 s or more in one person's turn starts a paragraph with its own time.
    pauses := [
        S(10.0, 12.0, "Me", "First."),
        S(13.9, 15.0, "Me", "Same paragraph."),
        S(17.0, 18.0, "Me", "After a pause."),
        S(19.0, 20.0, "Others", "Reply."),
    ]
    text := "[00:00:10] Me: First. Same paragraph.`r`n`r`n"
        . "[00:00:17] After a pause.`r`n`r`n"
        . "[00:00:19] Others: Reply.`r`n"
    Check(TranscriptText(pauses) = text, "Transcript with pauses was:`n" TranscriptText(pauses))
    Check(TranscriptPath("C:\Rec\a - Incomplete.wav", "txt") = "C:\Rec\a - Incomplete.txt", "Transcript must sit next to the WAV with the same name")
}

; #10: the meeting title and attendees kept when recording starts become the hint for the
; speech model, so names come out spelled right. "Last, First" reads as "First Last"; e-mail
; addresses are left out. Older recordings use the title in the file name; "Recording" gives none.
TestMeetingHint() {
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    ini := tmp "\meetings.ini"
    try {
        DirCreate(tmp)
        old := "C:\Rec\2026-11-12 100212 - Q4 budget - 0a0b0c0d - Incomplete.wav"
        Check(MeetingHint(ini, old) = "Q4 budget.", "No stored details gave '" MeetingHint(ini, old) "'")
        Check(MeetingHint(ini, "C:\Rec\2026-11-12 100212 - Recording - 0a0b0c0d.wav") = "", "A recording without a meeting must give no hint")
        SaveMeetingHint(ini, "1a2b3c4d", 'Weekly "sync"', "Nordmann, Kari`; Øyvind Ås`; kari@example.com`; `; Ola Hansen")
        wav := "C:\Rec\2026-11-12 100212 - Weekly sync - 1a2b3c4d.wav"
        hint := MeetingHint(ini, wav)
        Check(hint = 'Weekly "sync". Kari Nordmann, Øyvind Ås, Ola Hansen.', "Stored details gave '" hint "'")
        Check(MeetingHint(ini, old) = "Q4 budget.", "Another recording's details were used")
        many := ""
        loop 80
            many .= "Person Number" A_Index "`; "
        SaveMeetingHint(ini, "2a2b3c4d", "Town hall", many)
        long := MeetingHint(ini, "C:\Rec\x - Town hall - 2a2b3c4d.wav")
        Check(StrLen(long) <= 400 && InStr(long, "Town hall. Person Number1, "), "A long attendee list must be cut to 400 characters, got " StrLen(long))
        cmd := TranscribeCommand("py.exe", "C:\App", wav, "s.ini", "t.tsv", hint)
        Check(InStr(cmd, ' "t.tsv" "Weekly sync. Kari Nordmann, Øyvind Ås, Ola Hansen." '), "The hint must follow the transcript file, without inner quotes: " cmd)
    } finally {
        try DirDelete(tmp, true)
    }
}

; #7: reuse PodcastClipper's portable WhisperX; this app's own install wins when both exist.
; A Python without the whisperx package does not count.
TestFindTranscriber() {
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    own := tmp "\MeetingRecorder\transcriber"
    clipper := tmp "\PodcastEditorTools\whisperx-python"
    try {
        DirCreate(tmp)
        Check(FindTranscriber(tmp) = "", "Nothing installed, but found " FindTranscriber(tmp))
        DirCreate(clipper), FileAppend("", clipper "\python.exe")
        Check(FindTranscriber(tmp) = "", "Python without WhisperX was accepted")
        DirCreate(clipper "\Lib\site-packages\whisperx")
        Check(FindTranscriber(tmp) = clipper "\python.exe", "PodcastClipper's WhisperX was not found")
        DirCreate(own "\Lib\site-packages\whisperx"), FileAppend("", own "\python.exe")
        Check(FindTranscriber(tmp) = own "\python.exe", "This app's own install must win, got " FindTranscriber(tmp))
    } finally {
        try DirDelete(tmp, true)
    }
}

; #7: end to end with the real WhisperX on this PC. Windows' voice speaks for Others on the left,
; then for Me on the right; the transcript next to the WAV must say who said what, in order.
; Uses the cached large-v3 model, so it takes a minute or two.
; #7: transcribing failed at 72% with "[WinError 5] Access denied: ...transcribe.ini" because the
; app was reading the status file just when the transcriber replaced it. The transcriber must wait
; for the read to end instead of failing.
TestStatusWhileRead() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    DirCreate(tmp)
    status := tmp "\transcribe.ini"
    FileAppend("[Transcribe]`r`nState=Working`r`nPercent=70`r`n", status, "UTF-16")
    ; Open the way the app's IniRead does: others may read and write, but not replace it.
    h := DllCall("CreateFileW", "Str", status, "UInt", 0x80000000, "UInt", 0x3, "Ptr", 0, "UInt", 3, "UInt", 0x80, "Ptr", 0, "Ptr")
    try {
        Check(h != -1, "Could not open the status file for the test")
        code := "import sys; sys.path.insert(0, sys.argv[1]); import Transcribe; Transcribe.set_state(sys.argv[2], 'Working', 72, 'Finding who said what')"
        job := ComObject("WScript.Shell").Exec(Q(py) " -I -c " Q(code) " " Q(Root) " " Q(status))
        Sleep(1500)
        DllCall("CloseHandle", "Ptr", h), h := -1
        start := A_TickCount
        while !job.Status && A_TickCount - start < 15000
            Sleep(100)
        Check(job.Status && job.ExitCode = 0, "Writing the status while it was being read failed: " job.StdErr.ReadAll())
        Check(IniRead(status, "Transcribe", "Percent", "") = "72", "The status was not updated after the read ended")
    } finally {
        if h != -1
            DllCall("CloseHandle", "Ptr", h)
        try DirDelete(tmp, true)
    }
}
; #27: with the call on speakers, the Me lines repeated what others said, sometimes inside my own
; sentence. Words in Me that match Others at the same moment are left out; Others stays as it is.
TestEchoLeftOut() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    out := RunOut(Q(py) " -I " Q(Root "\tests\EchoTest.py") " " Q(Root))
    Check(Trim(out, " `r`n") = "done", Trim(out, " `r`n"))
}
; #26: the accurate model ran out of memory 14 minutes into a meeting and the try ended. That side
; is tried again with fewer pieces at once; other errors still end the try at once.
TestOutOfMemoryRetry() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    out := RunOut(Q(py) " -I " Q(Root "\tests\MemoryTest.py") " " Q(Root))
    Check(Trim(out, " `r`n") = "done", Trim(out, " `r`n"))
}
TestTranscribeSpeech() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    DirCreate(tmp)
    wav := tmp "\2026-11-13 093000 - Budget - 1a2b3c4d.wav"
    status := tmp "\transcribe.ini", segments := tmp "\transcribe.tsv"
    try {
        RunWait(PowerShell() " -File " Q(Root "\tests\Make-SpeechWav.ps1") " -Output " Q(wav)
            . ' -Others "Good morning everyone. Shall we look at the budget with Kenneth Aar?" -Me "Yes. Let us begin with the numbers." -Echo', , "Hide")
        Check(FileExist(wav), "Test speech was not generated")
        ; #12: stopped while writing down what you said, a new try keeps what others said and picks
        ; up there. The steps are reported as they go, so the app can say what it is doing.
        cmd := TranscribeCommand(py, Root, wav, status, segments, "Budget. Kenneth Aar.")
        Run(cmd, , "Hide", &pid)
        seen := Map(), start := A_TickCount
        while ProcessExist(pid) && A_TickCount - start < 600000 {
            step := IniRead(status, "Transcribe", "Step", "")
            seen[step] := true
            if step = "4" {
                ProcessClose(pid)
                break
            }
            Sleep(50)
        }
        Check(seen.Has("4"), "The transcriber never reached step 4 (writing down what you said); steps seen: " MapKeys(seen)
            . "`n" (FileExist(status ".log") ? SubStr(FileRead(status ".log", "UTF-8"), -1500) : "(no log)"))
        Check(seen.Has("1") || seen.Has("2"), "Getting ready was not reported as step 1 or 2; steps seen: " MapKeys(seen))
        ProcessWaitClose(pid, 10)
        ; #10: the meeting hint makes the speech model spell the name right.
        RunWait(cmd, , "Hide")
        log := FileRead(status ".log", "UTF-8")
        Check(InStr(log, "Picking up where it stopped"), "The second try did not pick up where the first stopped:`n" SubStr(log, 1, 1500))
        Check(IniRead(status, "Transcribe", "Resumed", "") = "1", "The status does not say it picked up where it stopped")
        Check(!DirExist(tmp "\parts") || !FileExist(tmp "\parts\*"), "Saved parts were left behind after the transcript was done")
        state := IniRead(status, "Transcribe", "State", "(no status)")
        Check(state = "Done", "Transcriber ended in " state ": " IniRead(status, "Transcribe", "Detail", "") "`n" (FileExist(status ".log") ? SubStr(FileRead(status ".log"), -1500) : ""))
        WriteTranscript(wav, segments)
        text := FileRead(TranscriptPath(wav, "txt"), "UTF-8")
        Check(RegExMatch(text, "is)^\[00:00:0\d\] Others: [^\r\n]*budget.*\R\R\[00:00:\d\d\] Me: [^\r\n]*numbers"), "Transcript was:`n" text)
        ; #27: the microphone also heard others from the speakers; that echo is not what I said.
        Check(!RegExMatch(text, "im)Me: .*(morning|budget)"), "Me repeats what others said:`n" text)
        Check(InStr(text, "Kenneth Aar", true), "The name from the hint was not spelled right:`n" text)
        Check(InStr(FileRead(TranscriptPath(wav, "srt"), "UTF-8"), "Me: "), "Subtitles were not written")
        ; #10: half the logical cores is as fast as all but one, and leaves the PC free for the call.
        threads := Max(1, EnvGet("NUMBER_OF_PROCESSORS") // 2)
        Check(RegExMatch(log, "m)^\d\d:\d\d:\d\d Threads: " threads "$"), "The transcriber did not use " threads " threads")
        ; #16: a try that hung left nothing to go on. Every line has its time, each stage says how
        ; long it took, and the log of the first try is kept when the second one starts.
        StrReplace(log, "=== Transcribing ", , , &tries)
        Check(tries = 2, "The log must keep both tries, but has " tries ":`n" SubStr(log, 1, 1500))
        Check(!RegExMatch(log, "m)^(?!\d\d:\d\d:\d\d )\S.*$", &bare), "A log line has no time: " (IsObject(bare) ? bare[0] : ""))
        Check(RegExMatch(log, "m)^\d\d:\d\d:\d\d Speech model ready in \d+\.\d s$"), "The log does not say how long loading the speech model took:`n" SubStr(log, 1, 1500))
        ; #26: the speech model and the word-timing model together ran out of memory. Both sides
        ; are written down first, then the speech model is freed, then the word timing loads.
        last := SubStr(log, InStr(log, "=== Transcribing ", , -1))
        order := ["Me transcript ready", "Speech model freed", "Word-timing model: starting", "Others word timing ready", "Me word timing ready"]
        at := 0
        for line in order {
            found := InStr(last, line, , at + 1)
            Check(found > at, "'" line "' is missing or out of order in the second try:`n" last)
            at := Max(found, at)
        }
    } finally {
        try DirDelete(tmp, true)
    }
}
; #16: transcribing sat at "Loading the speech model" for 30 minutes while a 3.85 GB word-timing
; model downloaded unseen. A download now says how much is done, and when the word-timing model
; makes no progress, the transcript goes on without it. A failed download says why.
TestModelDownload() {
    py := FindTranscriber(EnvGet("LOCALAPPDATA"))
    if py = "" {
        Out("      skipped: WhisperX is not installed on this PC")
        return
    }
    tmp := A_Temp "\MeetingRecorder-test-" A_TickCount
    DirCreate(tmp)
    try {
        job := ComObject("WScript.Shell").Exec(Q(py) " -I " Q(Root "\tests\FetchTest.py") " " Q(Root) " " Q(tmp))
        start := A_TickCount
        while !job.Status && A_TickCount - start < 60000
            Sleep(100)
        out := job.StdOut.ReadAll(), err := job.StdErr.ReadAll()
        Check(RegExMatch(out, "m)^left working out the time left \| less than a minute left \| about 12 min left \| about 1 h 40 min left$"), "Time left was said wrong:`n" out err)
        Check(RegExMatch(out, "m)^grew True .*Downloading the speech model / Downloading the speech model, only this first time: [1-4] of 4 MB, less than a minute left\."), "The speech model download did not show how much was done and the time left:`n" out err)
        Check(RegExMatch(out, "m)^during Writing down what others said / Also downloading the word-timing model, only this first time: 1 of 3 MB, less than a minute left\. Until it is done, times are less exact\.$"), "The word-timing model must download beside the steps, not hold them up:`n" out err)
        Check(RegExMatch(out, "m)^ticked Also downloading the word-timing model, only this first time: 2 of 3 MB"), "The background download progress did not move on its own:`n" out err)
        Check(RegExMatch(out, "m)^finished [1-5]$"), "The transcriber must wait for the background download before it ends:`n" out err)
        Check(RegExMatch(out, "m)^after \(empty\)$"), "A finished download must no longer show:`n" out err)
        Check(RegExMatch(out, "m)^stuck False ([2-9])$"), "A stuck download was not given up after 2 s:`n" out err)
        Check(InStr(out, "no progress"), "The log does not say the download made no progress:`n" out err)
        Check(InStr(out, "failed no network"), "A failed download must pass on its error:`n" out err)
    } finally {
        try DirDelete(tmp, true)
    }
}

; #8: the window came back as "Recording saved" when the news was the transcript. Its heading
; says what is new now, and a finished transcript can be made again.
TestNoticeView() {
    cases := [
        ["Saved", "", "Recording saved", "Transcribe", false],
        ["Incomplete", "", "Recording saved, but incomplete", "Transcribe", false],
        ["Saved", "busy", "Transcribing", "Cancel", false],
        ["Saved", "ready", "Transcript ready", "Open transcript", true],
        ["Incomplete", "ready", "Transcript ready", "Open transcript", true],
        ["Saved", "failed", "Transcription failed", "Try again", false],
        ["Saved", "queued", "Waiting to transcribe", "Cancel", false],
    ]
    for c in cases {
        v := NoticeView(c[1], c[2])
        Check(v.heading = c[3] && v.primary = c[4] && v.again = c[5],
            Format("{} / '{}': heading '{}', button '{}', again {}", c[1], c[2], v.heading, v.primary, v.again))
    }
    for name, kind in Map("C:\Rec\a - Recording - 1a2b3c4d.wav", "Saved", "C:\Rec\a - Recording - 1a2b3c4d - Incomplete.wav", "Incomplete"
        , "C:\Rec\a - Recording - 1a2b3c4d - Recovered incomplete.wav", "Incomplete")
        Check(RecordingKind(name) = kind, name " was taken as " RecordingKind(name))
}

; #34: two recordings saved close together started two transcriptions at once, which the PC
; cannot carry. Only one runs; the others wait in the order they were saved, each only once, and
; a waiting one can be taken out of the line.
TestTranscribeQueue() {
    a := "C:\Rec\a.wav", b := "C:\Rec\b.wav", c := "C:\Rec\c.wav"
    q := []
    Check(QueuePlace(q, a, "", false) = 0 && !q.Length, "Nothing runs: a must start now, not wait")
    Check(QueuePlace(q, a, a, true) = 0 && !q.Length, "a is being transcribed: it must not wait as well")
    Check(QueuePlace(q, b, a, true) = 1 && QueuePlace(q, c, a, true) = 2, "b and c must wait 1st and 2nd behind a")
    Check(QueuePlace(q, b, a, true) = 1 && q.Length = 2, "b added twice must wait once: " q.Length " waiting")
    Check(QueueRemove(q, b) && q.Length = 1 && q[1] = c, "Cancel on b must take it out and leave c")
    Check(!QueueRemove(q, b), "Taking out b again must say it was not waiting")
}

; #28: closing the app while transcribing lost that transcription and every waiting one. The line
; is kept on disk, the one being transcribed first, and read back in order. A recording that has
; left its folder, or that was cancelled, is not picked up again. Names like Ø survive.
TestQueueAfterRestart() {
    dir := A_Temp "\MeetingRecorder-queue-" A_TickCount
    DirCreate(dir)
    try {
        ini := dir "\queue.ini"
        a := dir "\a Møte.wav", b := dir "\b.wav", c := dir "\c.wav", gone := dir "\gone.wav"
        for f in [a, b, c]
            FileAppend("", f)
        SaveQueue(ini, a, true, [b, gone, c])
        q := LoadQueue(ini)
        Check(Join(q) = Join([a, b, c]), "Read back: " Join(q))
        SaveQueue(ini, a, false, [c])   ; a was cancelled or is done, b was taken out
        Check(Join(LoadQueue(ini)) = Join([c]), "After a and b left the line: " Join(LoadQueue(ini)))
        SaveQueue(ini, "", false, [])
        Check(!LoadQueue(ini).Length, "An empty line must read back empty")
        Check(!LoadQueue(dir "\none.ini").Length, "No file must read back empty")
    } finally DirDelete(dir, true)
}

; #18: a recording saved while another was transcribing showed "Gui has no window" errors. The old
; window was closed before the new one was made, and the transcribing timer updated the closed one
; in between. Whatever runs while a window is made or closed must find a window that is open.
TestNoticeReplaced() {
    global Completion := 0, CompletionWav := "", CompletionKind := ""
    problems := []
    Look(wParam, lParam, msg, hwnd) {
        global Completion
        if !IsObject(Completion)
            return
        try h := Completion.Hwnd
        catch {
            problems.Push("while a window was " (msg = 1 ? "made" : "closed") ", the app pointed at a closed window")
            return
        }
        if msg = 2 && hwnd = h
            problems.Push("the window the app shows was closed")
    }
    OnMessage(0x1, Look), OnMessage(0x2, Look)   ; WM_CREATE, WM_DESTROY
    wavA := "C:\Rec\2026-11-17 090000 - Budget - 1A2B3C4D.wav"
    wavB := "C:\Rec\2026-11-17 100000 - Market Demo - 5E6F7A8B.wav"
    try {
        first := ReplaceNotice(wavA, "Saved", "")
        firstHwnd := first.Hwnd
        second := ReplaceNotice(wavB, "Incomplete", "")
        Check(!problems.Length, Join(problems))
        Check(Completion = second && CompletionWav = wavB && CompletionKind = "Incomplete", "The app does not point at the new window")
        Check(!WinExist("ahk_id " firstHwnd), "The old window is still open")
    } finally {
        OnMessage(0x1, Look, 0), OnMessage(0x2, Look, 0)
        try Completion.Destroy()
        Completion := 0
    }
}

; #8: Dismiss looked like it ended the transcription, and the tray showed no way back to it.
; While transcribing, a status line at the top of the tray menu says how far it has come.
; #9: clicking the tray icon did nothing. One click opens the panel.
; #37: the menu had 9 items and 2 submenus. It keeps 5: what to do now (Start or Stop recording,
; never both), Recordings, Settings, Help and Exit. Clicking the icon opens the panel without a
; menu item for it; Help holds the version; Restart moved to Settings.
TestTrayMenu() {
    m := Menu()
    BuildTrayMenu(m)
    items := ["Start recording", "Recordings", "", "Settings", "Help", "Exit"]
    Check(Join(MenuLabels(m.Handle)) = Join(items), "Tray menu was: " Join(MenuLabels(m.Handle)))
    Check(DllCall("GetSubMenu", "Ptr", m.Handle, "Int", 1, "Ptr"), "Recordings must be a submenu")
    Check(!DllCall("GetSubMenu", "Ptr", m.Handle, "Int", 4, "Ptr"), "Help must open help, not a submenu")
    Check(TrayClick(0x202) = "panel", "A click on the tray icon must open the panel")
    Check(TrayClick(0x205) = "menu" && TrayClick(0x7B) = "menu", "A right-click must bring the menu, with Recordings up to date")
    Check(TrayClick(0x200) = "", "Moving the mouse over the icon must do nothing")
    for c in [["Manual only", "Start recording"], ["Starting", "Stop recording"], ["Recording", "Stop recording"]
        , ["Saving", "Start recording"], ["Attention required", "Start recording"]]
        Check(TrayActionText(c[1]) = c[2], c[1] ": the menu said " TrayActionText(c[1]) ", expected " c[2])
    SetTrayAction(m, "Stop recording")
    Check(MenuLabels(m.Handle)[1] = "Stop recording", "While recording the first item was " MenuLabels(m.Handle)[1])
    SetTrayAction(m, "Start recording")
    Check(Join(MenuLabels(m.Handle)) = Join(items), "After recording the menu was: " Join(MenuLabels(m.Handle)))

    Check(TrayStatusText("", 0) = "", "Idle must show no status line")
    Check(TrayStatusText("Error", 0) = "", "A failed transcription must show no status line")
    Check(TrayStatusText("Installing", 0) = "Getting the transcriber ready...", "Setup: " TrayStatusText("Installing", 0))
    Check(TrayStatusText("Working", 42) = "Transcribing: 42% done", "Working: " TrayStatusText("Working", 42))
    SetTrayStatus(m, "Transcribing: 5% done")
    Check(Join(MenuLabels(m.Handle)) = Join(["Transcribing: 5% done", ""]) "|" Join(items), "With status: " Join(MenuLabels(m.Handle)))
    SetTrayStatus(m, "Transcribing: 42% done")
    Check(Join(MenuLabels(m.Handle)) = Join(["Transcribing: 42% done", ""]) "|" Join(items), "After progress: " Join(MenuLabels(m.Handle)))
    SetTrayStatus(m, "")
    Check(Join(MenuLabels(m.Handle)) = Join(items), "After done: " Join(MenuLabels(m.Handle)))
    SetTrayStatus(m, "")
    Check(Join(MenuLabels(m.Handle)) = Join(items), "Removing twice changed the menu: " Join(MenuLabels(m.Handle)))
}

; #21: nothing showed what the app did when something went wrong. MeetingRecorder.log gets one
; timed line per event; past its size it moves to .1.log (then .2, .3) and the oldest is dropped.
TestLogRotation() {
    dir := A_Temp "\MeetingRecorder-tests\log-" A_TickCount
    DirCreate(dir)
    path := dir "\MeetingRecorder.log"
    try {
        WriteLog(path, "Started`r`nwith two lines")
        text := FileRead(path, "UTF-8")
        Check(RegExMatch(text, "^\d{4}-\d\d-\d\d \d\d:\d\d:\d\d\.\d{3} \[app\] Started with two lines`r`n$"), "Log line was: " text)
        FileDelete(path)
        loop 40
            WriteLog(path, Format("line {:02} xxxxxxxxxxxxxxxxxxxx", A_Index), 200)
        Check(!FileExist(dir "\MeetingRecorder.4.log"), "More than 3 older log files are kept")
        numbers := []
        for f in [dir "\MeetingRecorder.3.log", dir "\MeetingRecorder.2.log", dir "\MeetingRecorder.1.log", path] {
            Check(FileExist(f), "Missing " f)
            Check(FileGetSize(f) < 200 + 60, f " grew past its limit: " FileGetSize(f) " bytes")
            pos := 1
            while pos := RegExMatch(FileRead(f, "UTF-8"), "line (\d\d)", &m, pos)
                numbers.Push(Integer(m[1])), pos += m.Len
        }
        Check(numbers.Length && numbers[-1] = 40 && numbers[1] > 1, "Newest line must be last and the oldest dropped: " Join(numbers))
        for n in numbers
            Check(A_Index = 1 || n = numbers[A_Index - 1] + 1, "Lines are missing or out of order: " Join(numbers))
    } finally {
        try DirDelete(dir, true)
    }
}

; #11: only the latest recording could be opened. Tray menu › Recordings lists the 8 newest
; saved recordings, newest first, with when, the meeting name and whether it has a transcript,
; then Other recording... for any older one. #37: Open folder took its place, and the tray's own
; Open recordings folder item.
TestRecentRecordings() {
    dir := A_Temp "\MeetingRecorder-tests\recent"
    try DirDelete(dir, true)
    DirCreate(dir)
    try {
        now := "20261113150000"
        files := ["2026-11-13 140200 - Weekly sync - 0000000A.wav", "2026-11-13 140200 - Weekly sync - 0000000A.txt"
            , "2026-11-13 150000 - Recording - 0000000F.partial.wav"
            , "2026-11-13 093000 - Recording - 0000000B - Incomplete.wav"
            , "2026-11-12 110000 - Budget & plan - 0000000C.wav", "2026-11-12 110000 - Budget & plan - 0000000E.wav"
            , "2026-11-10 151500 - 1-1 Anna - 0000000D.wav"
            , "2026-10-02 100000 - Retro - 00000010.wav", "2026-10-01 100000 - Kickoff - 00000011.wav"
            , "2025-12-01 083000 - Old review - 00000012.wav", "2025-11-30 083000 - Too old - 00000013.wav"
            , "notes.wav", "notes.txt"]
        for f in files
            FileAppend("", dir "\" f)
        FileSetTime("20261113120000", dir "\notes.wav")
        sub := Menu()
        BuildRecordingsMenu(sub, dir, now)
        expected := ["Today 14:02 - Weekly sync`tTranscript", "Today 12:00 - notes`tTranscript", "Today 09:30 - Recording"
            , "Yesterday 11:00 - Budget && plan", "Yesterday 11:00 - Budget && plan (2)"
            , FormatTime("20261110", "ddd") " 15:15 - 1-1 Anna"
            , FormatTime("20261002", "d MMM") " 10:00 - Retro", FormatTime("20261001", "d MMM") " 10:00 - Kickoff"
            , "", "Open folder"]
        Check(Join(MenuLabels(sub.Handle)) = Join(expected), "Recordings menu was: " Join(MenuLabels(sub.Handle)))

        FileAppend("", dir "\2026-11-13 145900 - Standup - 00000014.wav")
        BuildRecordingsMenu(sub, dir, now)
        Check(MenuLabels(sub.Handle)[1] = "Today 14:59 - Standup" && MenuLabels(sub.Handle).Length = 10
            , "After a new recording, the menu was: " Join(MenuLabels(sub.Handle)))

        BuildRecordingsMenu(sub, dir "\missing", now)
        Check(Join(MenuLabels(sub.Handle)) = Join(["No recordings yet", "", "Open folder"]), "Empty folder: " Join(MenuLabels(sub.Handle)))
        state := DllCall("GetMenuState", "Ptr", sub.Handle, "UInt", 0, "UInt", 0x400, "UInt")
        Check(state & 0x3, "No recordings yet must be greyed out")

        Check(InStr(FormatTime("20251201", "d MMM yyyy"), "2025") && RecentLabel(dir "\2025-12-01 083000 - Old review - 00000012.wav", now)
            = FormatTime("20251201", "d MMM yyyy") " 08:30 - Old review", "A recording from last year must show its year")
    } finally
        try DirDelete(dir, true)
}

; #12: transcribing sat at 0% for minutes with no sign of what it was doing. The window lists the
; steps, ticks off the finished ones and shows the one now in bold, with a moving bar while it
; gets ready. The tray icon has a ring that fills (or spins while getting ready).
TestTranscribeProgress() {
    ; #37: four ticked steps were more than anyone needs while waiting. One line says how far it is
    ; and how long is left; the bar moves by itself while it gets ready.
    for c in [["Installing", 0, 0, 3, "", "Getting the transcriber ready. This happens only the first time."]
        , ["Working", 1, 0, 3, "", "Getting ready..."]
        , ["Working", 2, 10, 3, "", "Getting ready..."]
        , ["Working", 3, 2, 1, "", "2% done"]
        , ["Working", 3, 40, 10, "", "40% done, about 15 min left"]
        , ["Working", 4, 95, 20, "", "95% done, about 1 min left"]
        , ["Working", 4, 99, 20, "", "99% done, less than a minute left"]]
        Check(TranscribeLine(c[1], c[2], c[3], c[4], c[5]) = c[6], Format("{} step {} at {}%: '{}', expected '{}'", c[1], c[2], c[3], TranscribeLine(c[1], c[2], c[3], c[4], c[5]), c[6]))
    n := MakeNotice("C:\Rec\2026-11-13 095900 - Market Demo MEPS - 1A2B3C4D.wav", "Saved", "")
    try {
        Check(!HasControl(n, "Step1") && !HasControl(n, "Hide") && !HasControl(n, "Again"), "The window must not have the steps, Hide or a Transcribe again button")
        Check(n["ShowFile"].Type = "Link" && n["ShowFile"].Text = NoticeLinks(false), "Show in folder must be a link: '" n["ShowFile"].Text "'")
        Check(NoticeLinks(false) = '<a id="show">Show in folder</a>', "Links without a transcript: " NoticeLinks(false))
        Check(NoticeLinks(true) = '<a id="show">Show in folder</a>  ' Chr(0xB7) '  <a id="again">Transcribe again</a>', "Links with a transcript: " NoticeLinks(true))
    } finally
        n.Destroy()

    Check(TrayStatusText("Working", 0, 1) = "Transcribing: getting ready...", "Tray menu while loading: " TrayStatusText("Working", 0, 1))
    Check(TrayStatusText("Working", 10, 2) = "Transcribing: getting ready...", "Tray menu while finding speech: " TrayStatusText("Working", 10, 2))
    Check(TrayStatusText("Working", 42, 4) = "Transcribing: 42% done", "Tray menu while writing: " TrayStatusText("Working", 42, 4))
    Check(TranscribeTip(0, 1, "Loading the speech model") = "Transcribing: getting ready, loading the speech model", "Tooltip while loading: " TranscribeTip(0, 1, "Loading the speech model"))
    Check(TranscribeTip(42.4, 4, "Writing down what you said") = "Transcribing: 42%, writing down what you said", "Tooltip while writing: " TranscribeTip(42.4, 4, "Writing down what you said"))
    ; #16: a model download took half an hour unseen. The window says it is downloading, how much
    ; is done, the time left, and that it happens only the first time.
    dl := "Downloading the speech model, only this first time: 0.4 of 1.6 GB, about 12 min left."
    Check(TranscribeLine("Working", 1, 0, 3, dl) = dl, "While the speech model downloads, the line must say so: " TranscribeLine("Working", 1, 0, 3, dl))
    Check(TranscribeLine("Working", 3, 40, 10, "Also downloading the word-timing model") = "40% done, about 15 min left`nAlso downloading the word-timing model"
        , "A background download goes under the progress: " TranscribeLine("Working", 3, 40, 10, "Also downloading the word-timing model"))

    ; The ring on the icon, read from its pixels: white where it has filled, grey where it has not.
    s := 32, right := [27, 16], left := [5, 16], bottomRight := [24, 24], topLeft := [8, 8]
    for c in [[0, -1, [right, left], []], [50, -1, [left], [right]], [100, -1, [], [right, left]], [0, 0, [topLeft], [bottomRight]]] {
        bmp := RingBitmap(s, c[1], c[2])
        try {
            for p in c[3]
                Check(PixelIs(bmp, p, "grey"), Format("{}% spin {}: ring at {},{} must be unfilled, was {:08X}", c[1], c[2], p[1], p[2], Pixel(bmp, p)))
            for p in c[4]
                Check(PixelIs(bmp, p, "white"), Format("{}% spin {}: ring at {},{} must be filled, was {:08X}", c[1], c[2], p[1], p[2], Pixel(bmp, p)))
            Check(PixelIs(bmp, [16, 16], "red"), Format("The red dot is gone at {}%, centre was {:08X}", c[1], Pixel(bmp, [16, 16])))
        } finally
            DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    }
    h := TrayRingIcon(42)
    Check(h, "No tray icon was made")
    DllCall("DestroyIcon", "Ptr", h)
}
Pixel(bmp, p) {
    DllCall("gdiplus\GdipBitmapGetPixel", "Ptr", bmp, "Int", p[1], "Int", p[2], "UInt*", &argb := 0)
    return argb
}
PixelIs(bmp, p, kind) {
    argb := Pixel(bmp, p), r := (argb >> 16) & 255, g := (argb >> 8) & 255, b := argb & 255
    if kind = "white"
        return r > 200 && g > 200 && b > 200
    if kind = "red"
        return r > 180 && g < 120 && b < 120
    return r < 140 && g < 140 && b < 140 && Abs(r - b) < 40
}
FontWeight(c) {
    lf := Buffer(92, 0)
    DllCall("GetObjectW", "Ptr", SendMessage(0x31, 0, 0, c), "Int", 92, "Ptr", lf)
    return NumGet(lf, 16, "Int")
}

; #8: Help opens a topic from the tray menu; About says which version this is.
; #29: help is short lines, not paragraphs: what it is, the steps and keys, and the detail behind
; More as short items. A topic about a window shows a fresh picture of that window, with a
; numbered badge on each thing in the list beside it. Things not on screen just now say so.
TestHelpAndAbout() {
    topic := {title: "Demo", what: "What it is.", steps: ["Do this.", "Then that."], keys: [["Ctrl + Alt + R", "Start or stop."]], legend: [], more: ["Extra detail.", "More detail."]}
    seen := ShownTexts(g := MakeHelp(topic)), g.Destroy()
    Check(seen = "Demo|What it is.|1. Do this.`n2. Then that.|Ctrl + Alt + R: Start or stop.|More|Close", "Help showed: " seen)
    seen := ShownTexts(g := MakeHelp(topic, 0, "more")), g.Destroy()
    Check(seen = "Demo|• Extra detail.`n• More detail.|Back|Close", "Help › More showed: " seen)
    bare := {title: "Bare", what: "Only this.", steps: [], keys: [], legend: []}
    seen := ShownTexts(g := MakeHelp(bare)), g.Destroy()
    Check(seen = "Bare|Only this.|Close", "Help without steps or More showed: " seen)

    legend := [["Panel.Status", "Status"], ["?Panel.Name", "The name"], ["Panel.Action", "Start or stop"]]
    p := MakePanel()   ; hidden, like the panel when the user closed it
    shot := HelpShot(p, legend)
    try {
        Check(!DllCall("IsWindowVisible", "Ptr", p.Hwnd), "Taking the picture left the hidden panel on screen")
        Check(shot.spots[1] && !shot.spots[2] && shot.spots[3], "Badges must be on Status and Action only, not on the hidden name")
        Check(BitmapPixel(shot.hbm, 1, 1) != 0, "The picture of the hidden panel is black")
        r := shot.badge // 2
        for i in [1, 3]
            Check(BitmapPixel(shot.hbm, shot.spots[i].x - r * 0.6, shot.spots[i].y) = 0xB16300, "No blue badge " i " on the picture")
        h := MakeHelp({title: "Panel help", what: "The panel.", steps: [], keys: [], legend: legend, view: "Panel"}, shot)
        seen := ShownTexts(h)
        pic := 0
        for c in h
            if c.Type = "Pic"
                pic := c
        h.Destroy()
        Check(pic, "Help about the panel shows no picture")
        Check(seen = "Panel help|The panel.|1|Status|2|The name (not on screen now)|3|Start or stop|Close", "Help about the panel showed: " seen)
    } finally {
        DllCall("DeleteObject", "Ptr", shot.hbm)
        p.Destroy()
    }
    Check(InStr(AboutText("1.2.3"), "Version 1.2.3"), "About text was:`n" AboutText("1.2.3"))
    ; #37: Help in the tray menu opens one window: the version, then every topic as a link.
    a := MakeAbout("1.2.3", Root "\MeetingRecorder.ico")
    try {
        for topic in HelpTopics()
            Check(InStr(a["Topics"].Text, '<a id="' A_Index '">' topic.title '</a>'), "Help does not list " topic.title ": " a["Topics"].Text)
        Check(a["OK"].Text = "Close", "Help's button said " a["OK"].Text)
    } finally a.Destroy()

    ; Opened as from the tray menu: More shows the detail and Back returns, in the same place.
    global HelpTestView := MakePanel()
    topic := HelpTopics()[1]
    try {
        HelpPage(topic, "main", true)
        pages := []
        loop 3 {
            hwnd := WinExist("Meeting Recorder help ahk_pid " ProcessExist())
            Check(hwnd, "No help window after " (A_Index = 1 ? "opening help" : "a click"))
            h := GuiFromHwnd(hwnd)
            WinGetPos(&x, &y, , , hwnd)
            pic := false
            for c in h
                pic := pic || c.Type = "Pic"
            pages.Push({texts: ShownTexts(h), x: x, y: y, pic: pic})
            if A_Index < 3 {
                ControlClick(h[A_Index = 1 ? "More" : "Back"])
                Sleep(100)
            }
        }
        Check(pages[1].pic && InStr(pages[1].texts, "|More|Close"), "Help opened without its picture or More: " pages[1].texts)
        Check(InStr(pages[2].texts, "• " topic.more[1]) && InStr(pages[2].texts, "|Back|Close"), "More showed: " pages[2].texts)
        Check(pages[3].texts = pages[1].texts, "Back showed: " pages[3].texts)
        Check(pages[2].x = pages[1].x && pages[2].y = pages[1].y && pages[3].y = pages[1].y, "Help moved when switching pages")
    } finally {
        while hwnd := WinExist("Meeting Recorder help ahk_pid " ProcessExist())
            WinClose(hwnd), Sleep(50)
        HelpTestView.Destroy()
    }
}
; True when the window has a control with this v-name.
HasControl(g, name) {
    try return !!g[name]
    return false
}
; Stand-ins for the app's window lookup and log, so HelpPage() can run here.
HelpView(view) => {g: HelpTestView, temp: false}
AppLog(text) => 0
; The text of each control the user can see, in order, joined by |.
ShownTexts(g) {
    texts := []
    for c in g
        if c.Visible && c.Type != "Pic" && c.Text != ""
            texts.Push(c.Text)
    return Join(texts)
}
; The colour (0xBBGGRR) of one pixel of a bitmap.
BitmapPixel(hbm, x, y) {
    dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    old := DllCall("SelectObject", "Ptr", dc, "Ptr", hbm, "Ptr")
    c := DllCall("GetPixel", "Ptr", dc, "Int", Round(x), "Int", Round(y), "UInt")
    DllCall("SelectObject", "Ptr", dc, "Ptr", old)
    DllCall("DeleteDC", "Ptr", dc)
    return c
}

; #8: the app has its own icon. It is set before the first window, so windows and message boxes
; get it too, and every toast uses it instead of a generic one.
TestAppIcon() {
    path := Root "\MeetingRecorder.ico"
    Check(FileExist(path), "MeetingRecorder.ico is missing")
    f := FileOpen(path, "r")
    reserved := f.ReadUShort(), type := f.ReadUShort(), count := f.ReadUShort(), sizes := Map()
    loop count {
        w := f.ReadUChar(), f.Pos += 15
        sizes[w = 0 ? 256 : w] := true
    }
    f.Close()
    Check(reserved = 0 && type = 1, "MeetingRecorder.ico is not an icon file")
    for size in [16, 32, 48, 256]
        Check(sizes.Has(size), "MeetingRecorder.ico has no " size " px image")
    src := FileRead(Root "\MeetingRecorder.ahk", "UTF-8")
    iconAt := RegExMatch(src, 'm)^TraySetIcon\(A_ScriptDir "\\MeetingRecorder\.ico"\)')
    Check(iconAt && iconAt < InStr(src, "Gui("), "TraySetIcon(MeetingRecorder.ico) must run before the first window is made")
    pos := 1
    while pos := RegExMatch(src, "TrayTip\(([^\r\n]*)\)", &m, pos) {
        Check(RegExMatch(m[1], ",\s*0x24$"), "Toast without the app icon: " m[0])
        pos += m.Len
    }
}

; #9: the windows looked broken: an empty half beside the panel buttons, a big gap above the
; Recording saved buttons, a folder box that wrapped with scroll arrows, buttons not where Windows
; puts them. Build each window as the user gets it and check what would show on screen.
TestWindowLayout() {
    wav := "C:\Rec\2026-11-13 082847 - Weekly planning with the product team and the design group - BFA76E00.wav"
    windows := []
    windows.Push(["Panel", MakePanel()])
    for phase in ["Started", "Ended", "Limit"] {
        v := RecordingLines("03:30:00", "Ctrl + Alt + R", phase, "Weekly planning with the product team and the design group", 240)
        p := MakePanel()
        p["Status"].Text := v.status, p["Hint"].Text := v.hint, p["Action"].Text := v.action
        p["NotNow"].Visible := v.other != "", p["NotNow"].Text := v.other
        SetPanelName(p, true, "Weekly planning with the product team and the design group")
        windows.Push(["Panel, call " phase, p])
    }
    p := MakePanel()
    SetPanelName(p, true, "")
    SetPanelTell(p, true)
    SetPanelLevels(p, true, "62 5")
    windows.Push(["Panel, recording", p])
    windows.Push(["Rename", MakeRename("Weekly planning with the product team and the design group", [{subject: "Budget", allDay: false}])])
    windows.Push(["Recording saved", MakeNotice(wav, "Saved", "")])
    n := MakeNotice(wav, "Incomplete", "The microphone stopped working.")
    n["TranscribeProgress"].Visible := true, n["TranscribeProgress"].Value := 72
    n["TranscribeStatus"].Text := TranscribeLine("Working", 4, 72, 12, "")
    n["TranscribeStatus"].Visible := true, n["ShowFile"].Text := NoticeLinks(true)
    n["Transcribe"].Text := "Open transcript"
    LayoutNotice(n)
    windows.Push(["Recording saved while transcribing", n])
    windows.Push(["Settings", MakeSettings("C:\Users\someone\OneDrive - A Long Company Name\Documents\Meeting Recordings", "^!r", true, true, false)])
    windows.Push(["Settings with Outlook", MakeSettings("C:\Rec", "^!r", true, true, true)])
    windows.Push(["Settings while recording", MakeSettings("C:\Rec", "^!r", true, true, true, "", "", "", "", true, true)])
    windows.Push(["About", MakeAbout("1.2.3", Root "\MeetingRecorder.ico")])
    ; #29: help about a window shows a picture of it; the fullest versions of each window here.
    views := Map("Panel", p, "Saved", n)
    for w in windows
        if w[1] = "Settings with Outlook"
            views["Settings"] := w[2]
    shots := []
    for topic in HelpTopics() {
        shot := topic.HasOwnProp("view") ? HelpShot(views[topic.view], topic.legend) : 0
        if shot
            shots.Push(shot)
        windows.Push(["Help: " topic.title, MakeHelp(topic, shot)])
        if topic.HasOwnProp("more")
            windows.Push(["Help: " topic.title " › More", MakeHelp(topic, shot, "more")])
    }
    try {
        problems := ""
        for w in windows {
            try CheckLayout(w[1], w[2])
            catch as e
                problems .= "`n      " e.Message
        }
        for w in windows
            if w[1] = "Settings"
                settings := w[2]
        if DllCall("GetWindowLong", "Ptr", settings["Folder"].Hwnd, "Int", -16, "Int") & 0x4
            problems .= "`n      Settings: the folder box must be one line"
        Check(problems = "", SubStr(problems, 8))
    } finally {
        for w in windows
            w[2].Destroy()
        for shot in shots
            DllCall("DeleteObject", "Ptr", shot.hbm)
    }
}

; What the user sees in a window: margins the same all round, nothing overlapping, no row
; further than 20 px from the next, no text cut off, and the buttons at the bottom right.
CheckLayout(name, g) {
    g.Show("Hide AutoSize")
    ; #29: help for Transcribe a recording ran off the bottom of a laptop screen, hiding Close.
    ; Every window must fit 1920 x 1080 at 150 %: 1280 x 720 points, less the taskbar.
    rect := Buffer(16, 0)
    DllCall("GetWindowRect", "Ptr", g.Hwnd, "Ptr", rect)
    ow := (NumGet(rect, 8, "Int") - NumGet(rect, 0, "Int")) * 96 // A_ScreenDPI
    oh := (NumGet(rect, 12, "Int") - NumGet(rect, 4, "Int")) * 96 // A_ScreenDPI
    Check(ow <= 1280 && oh <= 670, Format("{}: the window is {} x {} points, more than a 1080p screen at 150 % shows (1280 x 670)", name, ow, oh))
    g.GetClientPos(, , &cw, &ch)
    boxes := []
    for c in g {
        if !c.Visible
            continue
        c.GetPos(&x, &y, &w, &h)
        boxes.Push({c: c, x: x, y: y, r: x + w, b: y + h})
        Check(TextFits(c), name ": text is cut off in " c.Type " '" c.Text "'")
    }
    left := top := 9999, right := bottom := 0
    for b in boxes
        left := Min(left, b.x), top := Min(top, b.y), right := Max(right, b.r), bottom := Max(bottom, b.b)
    Check(left >= 8 && top >= 8, name ": controls touch the window edge")
    Check(Abs((cw - right) - left) <= 3, Format("{}: margin is {} on the left but {} on the right", name, left, cw - right))
    Check(Abs((ch - bottom) - top) <= 3, Format("{}: margin is {} at the top but {} at the bottom", name, top, ch - bottom))
    for a in boxes
        for b in boxes
            if a !== b && a.x < b.r && b.x < a.r && a.y < b.b && b.y < a.b
                Check(false, name ": '" a.c.Text "' overlaps '" b.c.Text "'")
    ; Rows: controls whose heights overlap. Then the gap between one row and the next.
    rows := []
    for b in SortBy(boxes, "y") {
        if rows.Length && b.y < rows[-1].b {
            rows[-1].b := Max(rows[-1].b, b.b), rows[-1].items.Push(b)
        } else rows.Push({y: b.y, b: b.b, items: [b]})
    }
    loop rows.Length - 1
        Check(rows[A_Index + 1].y - rows[A_Index].b <= 20, Format("{}: {} px of empty space above '{}'", name, rows[A_Index + 1].y - rows[A_Index].b, rows[A_Index + 1].items[1].c.Text))
    last := rows[-1].items
    edge := 0
    for b in last {
        Check(b.c.Type = "Button", name ": the bottom row must hold only buttons, found '" b.c.Text "'")
        Check(b.y = last[1].y && b.b = last[1].b, name ": buttons in the bottom row are not lined up")
        edge := Max(edge, b.r)
    }
    Check(Abs(edge - right) <= 1, name ": the last button does not line up with the right edge")
}
; True when the control's text fits in it at its own font.
TextFits(c) {
    if c.Type != "Text" && c.Type != "Button" && c.Type != "CheckBox" && c.Type != "Link"
        return true
    style := DllCall("GetWindowLong", "Ptr", c.Hwnd, "Int", -16, "Int")
    if c.Type = "Text" && (style & 0x1F) >= 3   ; icon or picture
        return true
    text := c.Type = "Link" ? RegExReplace(c.Text, "<[^>]+>") : c.Text
    rect := Buffer(16, 0)
    DllCall("GetClientRect", "Ptr", c.Hwnd, "Ptr", rect)
    w := NumGet(rect, 8, "Int"), h := NumGet(rect, 12, "Int")
    pad := c.Type = "Button" ? Round(16 * A_ScreenDPI / 96) : c.Type = "CheckBox" ? Round(20 * A_ScreenDPI / 96) : 0
    hdc := DllCall("GetDC", "Ptr", c.Hwnd, "Ptr")
    old := DllCall("SelectObject", "Ptr", hdc, "Ptr", SendMessage(0x31, 0, 0, c), "Ptr")
    calc := Buffer(16, 0)
    NumPut("Int", w - pad, calc, 8)
    single := c.Type != "Text" && c.Type != "Link"
    DllCall("DrawTextW", "Ptr", hdc, "Str", text, "Int", -1, "Ptr", calc, "UInt", 0x400 | 0x800 | (single ? 0x20 : 0x10))
    DllCall("SelectObject", "Ptr", hdc, "Ptr", old)
    DllCall("ReleaseDC", "Ptr", c.Hwnd, "Ptr", hdc)
    needW := NumGet(calc, 8, "Int"), needH := NumGet(calc, 12, "Int")
    if c.Type = "Text" && style & 0xC000   ; ends in ... when too long: one line is enough
        return needH <= h || h >= Round(16 * A_ScreenDPI / 96)
    return needW <= w - pad && needH <= h
}
SortBy(list, key) {
    sorted := []
    for item in list {
        i := sorted.Length
        while i >= 1 && sorted[i].%key% > item.%key%
            i--
        sorted.InsertAt(i + 1, item)
    }
    return sorted
}

; #9: "Manual only" and "Preparing audio backend" meant nothing to users, and the Recording saved
; window showed the raw file name with its time stamp and id.
TestPlainWords() {
    for state in ["Installing", "Manual only", "Starting", "Saving"] {
        v := PanelLines(state, "Ctrl + Alt + R")
        Check(!RegExMatch(v.status v.hint, "i)manual only|backend|capture"), state " shows jargon: " v.status " / " v.hint)
    }
    v := PanelLines("Manual only", "Ctrl + Alt + R")
    Check(v.status = "Ready to record" && v.hint = "Or press Ctrl + Alt + R", "Ready panel says: " v.status " / " v.hint)
    ; #37: the ready panel has one button that says what it does, as wide as the panel.
    p := MakePanel()
    try {
        Check(p["Action"].Text = "Start recording", "The ready panel's button said '" p["Action"].Text "'")
        Check(!p.HasOwnProp("Settings") && !HasControl(p, "Settings"), "The panel must not have a Settings button; Settings is in the tray menu")
    } finally p.Destroy()
    stamp := "20261113082847"
    when := FormatTime(stamp, "LongDate") ", " FormatTime(stamp, "HH:mm")
    cases := [
        ["C:\Rec\2026-11-13 082847 - Weekly planning - BFA76E00.wav", "Weekly planning", when],
        ["C:\Rec\2026-11-13 082847 - Recording - BFA76E00 - Incomplete.wav", "Recording", when],
        ["C:\Rec\2026-11-13 082847 - Budget - Q4 - 0A1B2C3D - Recovered incomplete.wav", "Budget - Q4", when],
        ["C:\Rec\my interview.wav", "my interview", ""],
    ]
    for c in cases {
        t := RecordingTitle(c[1])
        Check(t.name = c[2] && t.when = c[3], c[1] " showed '" t.name "' / '" t.when "'")
    }
}

; ---------------------------------------------------------------- helpers

; Labels of a menu as the user sees them, by position; separators are "".
MenuLabels(hMenu) {
    labels := []
    loop DllCall("GetMenuItemCount", "Ptr", hMenu, "Int") {
        buf := Buffer(512, 0)
        DllCall("GetMenuStringW", "Ptr", hMenu, "UInt", A_Index - 1, "Ptr", buf, "Int", 256, "UInt", 0x400)
        labels.Push(StrGet(buf))
    }
    return labels
}
MapKeys(m) {
    s := ""
    for k in m
        s .= (s = "" ? "" : ", ") (k = "" ? "(none)" : k)
    return s
}
Join(list) {
    s := ""
    for x in list
        s .= (A_Index > 1 ? "|" : "") x
    return s
}
; Stand-ins for the app's menu commands, so BuildTrayMenu() can be built here.
Toggle(*) => 0
OpenRecording(*) => 0
OpenFolder(*) => 0
Settings(*) => 0
ShowHelp(*) => 0
ShowAbout(*) => 0
Repair(*) => 0
OpenLog(*) => 0
Quit(*) => 0
Restart(*) => 0
ShowTranscribing(*) => 0
ShowPanel(*) => 0

Out(text) => FileAppend(text "`n", "*", "UTF-8")
Q(s) => '"' s '"'
PowerShell() => Q(A_WinDir "\System32\WindowsPowerShell\v1.0\powershell.exe") " -NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass"

Check(condition, message) {
    if !condition
        throw Error(message)
}

WordCount(text) {
    text := Trim(RegExReplace(text, "\s+", " "))
    return text = "" ? 0 : StrSplit(text, " ").Length
}

CompareVersions(a, b) {
    pa := StrSplit(a, "."), pb := StrSplit(b, ".")
    loop 3 {
        if Integer(pa[A_Index]) != Integer(pb[A_Index])
            return Integer(pa[A_Index]) > Integer(pb[A_Index]) ? 1 : -1
    }
    return 0
}

; Returns [{version, date, items}] newest first as written. Wrapped item lines are joined.
ReadChangelog() {
    versions := [], current := ""
    for line in StrSplit(StrReplace(FileRead(Root "\CHANGELOG.md", "UTF-8"), "`r"), "`n") {
        if SubStr(line, 1, 3) = "## " {
            if !RegExMatch(line, "^## (\S+) - (\S+)$", &m)
                throw Error("Heading must be '## X.Y.Z - YYYY-MM-DD': " line)
            current := {version: m[1], date: m[2], items: []}
            versions.Push(current)
        } else if SubStr(line, 1, 2) = "- " {
            if !IsObject(current)
                throw Error("Item before the first version: " line)
            current.items.Push(line)
        } else if RegExMatch(line, "^  \S") && IsObject(current) && current.items.Length {
            current.items[-1] .= " " Trim(line)
        }
    }
    return versions
}
