# Meeting Recorder

Record your calls. Get a transcript. Nothing leaves your PC.

## Use it

1. Join a Teams call. Recording starts by itself.
   *(Any other app: press **Ctrl+Alt+R**.)*
2. Hang up, or press **Stop**.
3. The transcript is written for you. Click **Open transcript** when it is ready.

That's it.

## Who said what

| Transcript says | Who | Recorded from |
| --- | --- | --- |
| **Me** | You | Your microphone |
| **Others** | Everyone else in the call | Your speakers or headset |

They are recorded apart, so the transcript never mixes them up. A bar stays
empty while someone talks? Pick the right speakers or microphone in **Settings**
(right-click the red dot by the clock).

**Only want your own words?** Pick *Only me* on first start (or in Settings) to
keep just what you said and promised. Best with a headset.

## Why

- **No bot joins the call.** No upload, no cloud, no account.
- **It starts with the call,** so you never lose the first five minutes.
- **It knows which words are yours,** without guessing.

## Before you rely on it

- The others are not told automatically. Click **Tell the others** on the panel
  and paste the notice in the meeting chat. Follow the rules where you work.
- Muting yourself in Teams may not mute the recording.
- At 3:30 it asks **Keep going?** No answer, and it stops at 4:00.

## Install

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Put this folder somewhere it can stay, and run `MeetingRecorder.ahk`.

No admin rights needed. The first start downloads the audio backend (about a
minute). The first transcript downloads the speech model (about 5 GB, once).
Windows 10/11.

## For developers

    pwsh -NoProfile -File tests\Run-Tests.ps1

Rules for changes are in [CLAUDE.md](CLAUDE.md). What changed is in
[CHANGELOG.md](CHANGELOG.md).
