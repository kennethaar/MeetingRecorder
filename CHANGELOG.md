# Changelog

## 0.18.0 - 2026-12-02

- Record a meeting: half an hour before the time limit, the panel asks Keep
  going? Click it to record 4 more hours, as often as you like. Past 5 hours
  the recording goes on in a new part. With no answer it stops at 4:00, and
  the clock counts the whole session (#40).

## 0.17.1 - 2026-12-02

- Transcribe a recording: the Recording saved window opens when a recording
  is saved, instead of an "Invalid callback function" error. Help's topic
  links work too (#37).

## 0.17.0 - 2026-12-02

- Transcribe a recording: every recording is transcribed as soon as it is
  saved. Click Cancel if you do not want it; the recording is kept. The
  window opens where the panel was, so it all happens in one place (#35).
- Transcribe a recording: one recording is transcribed at a time. The next
  one waits and starts by itself, and Cancel takes it out of the line (#34).
- Transcribe a recording: if the app closes while transcribing, it goes on
  where it stopped the next time it starts, and so do the recordings waiting
  in line. One you cancelled is left alone (#28).
- Record a meeting: Tell the others, under the hint while you record, copies a
  short notice that this meeting is recorded on your PC. Paste it in the
  meeting chat with Ctrl+V. Nothing is copied unless you click (#38).
- Settings: Record Only me keeps just your microphone, for what you said and
  promised. The first start asks which you want. The transcript has only your
  lines and takes about half as long. Best with a headset (#39).
- Record a meeting: the sound bars say where each side comes from: Others is
  your speakers, Me is your microphone (#33).
- Settings: pick the speakers that record Others, the same way as the
  microphone, with a bar to test them. All speakers and headsets stays the
  default; pick one if the Others bar stays empty while people talk (#36).
- Tray menu: five items instead of nine. The first says what it will do,
  Start recording or Stop recording. Help lists every topic and the version.
  Open folder is at the bottom of Recordings, and Restart the app is in
  Settings (#37).
- Record a meeting: the panel has one button, Start recording or Stop. Discard
  joins it while a Teams call is on; Keep recording is gone, since doing
  nothing keeps it (#37).
- Transcribe a recording: one line says how far it is and the time left,
  instead of four steps. Show in folder and Transcribe again are links, and
  closing the window hides it (#37).
- Settings: Meetings are mostly in English or another language, instead of
  Fast or Accurate. Start with Windows and the Teams choices are under
  Automatic. The first start no longer opens Settings (#37).

## 0.16.1 - 2026-12-01

- Record a meeting: the Others and Me bars follow the sound at once, also in
  the first seconds of a recording (#24).

## 0.16.0 - 2026-12-01

- Tray menu: Help now shows a fresh picture of the window it is about, with
  numbers that match a short list beside it. Detail is under More as short
  items, so help fits a laptop screen (#29).

## 0.15.2 - 2026-11-30

- Settings: Open log file and Repair audio backend are now in Settings, under
  If something goes wrong, so the tray menu is shorter. Repair is greyed out
  while you record (#30).

## 0.15.1 - 2026-11-30

- Transcribe a recording: Accurate no longer stops when the PC runs low on
  memory. It loads one big model at a time and slows down instead of
  stopping. Norwegian word timing is about twice as fast, and Settings now
  says how long each choice takes (#26).

## 0.15.0 - 2026-11-30

- Record a meeting: the panel shows two sound bars while you record, one for
  Others and one for Me, so you can see that both sides are recorded. If a bar
  stays empty while someone talks, that side is not reaching the recording (#24).

## 0.14.0 - 2026-11-30

- Record a meeting: Rename gives a recording the right name, while you record
  or after it is saved. Type a name, or pick one of today's meetings from
  Outlook; the transcript follows the new name (#25).

## 0.13.2 - 2026-11-30

- Transcribe a recording: Me no longer repeats what others said when the call
  plays on speakers. Words your microphone heard from the speakers at the same
  moment are left out of Me; the recording stays as it is. Transcribe an older
  recording again to clean up its transcript (#27).

## 0.13.1 - 2026-11-30

- Record a meeting: long recordings no longer stop with "Buffer full". The app
  keeps each speaker and microphone in step with the PC clock, and if a
  recording still stops early during a Teams call, a new one starts at once
  (#22).

## 0.13.0 - 2026-11-25

- Settings: Start with Windows starts the app when you sign in to Windows. It
  is on unless you turn it off, and the app keeps its Startup folder shortcut
  right even if the app's folder moves (#20).

## 0.12.0 - 2026-11-25

- Tray menu: Open log file shows what the app did and when, to find out what
  went wrong. Recordings, Teams calls, microphones, transcripts and errors are
  all in it. Older lines move to MeetingRecorder.1.log to .3.log (#21).

## 0.11.0 - 2026-11-17

- Tray menu: Restart closes the app and starts it again. A recording that is
  running is saved first (#19).

## 0.10.1 - 2026-11-17

- Transcribe a recording: A recording saved while another one is being
  transcribed no longer shows "Gui has no window" errors (#18).

## 0.10.0 - 2026-11-16

- Teams calls: Recording starts as soon as a Teams call starts, so you get the
  whole call even if you see the panel late. Click Keep recording, or Discard
  to move it to the Recycle Bin. If you do nothing, it is kept (#17).

## 0.9.2 - 2026-11-16

- Transcribe a recording: Transcribing starts at once, while the word-timing
  model for a new language downloads in the background. Until it is there, the
  times are less exact. A model download shows how much is done, the time
  left, and that it happens only the first time (#16).

## 0.9.1 - 2026-11-16

- Transcribe a recording: When a speech model has to be downloaded first, the
  window says so and shows how much is done, instead of "Loading the speech
  model" for half an hour. If the word-timing model download stops, the
  transcript is made without it. Each try is logged with times in
  transcribe.ini.log (#16).

## 0.9.0 - 2026-11-14

- Transcribe a recording: Transcribing is about twice as fast and uses less
  memory, with a speech model that also misses fewer words (#15).
- Settings: Pick Fast or Accurate under Transcribe with. Accurate is slower
  and suits meetings in other languages than English (#15).

## 0.8.0 - 2026-11-14

- Settings: Pick the microphone that records you. A bar moves when it hears
  you, so you can check it before a call, and it says so when Windows has
  muted the microphone (#14).
- Record a meeting: If your microphone stops during a call, recording goes
  on with the Windows default instead of stopping (#14).

## 0.7.1 - 2026-11-14

- Record a meeting: What others say is now recorded from every speaker and
  headset that is on, not only from the Windows default one. Before, a call
  played on the laptop speakers while a headset was connected was saved
  silent (#13).

## 0.7.0 - 2026-11-13

- Transcribe a recording: If transcribing stops, Try again picks up where it
  stopped. What others said is kept once it is done, so it is not done
  twice (#12).
- Transcribe a recording: The window lists the steps and ticks them off, and
  the bar moves while it gets ready instead of sitting at 0% (#12).
- Tray menu: A ring round the tray icon fills as transcribing goes on, and
  spins while it gets ready. Hover to see the percent and the step (#12).

## 0.6.1 - 2026-11-13

- Transcribe a recording: A long transcription no longer stops halfway with
  "Access denied" on transcribe.ini. That happened when the app checked the
  progress just as the transcriber updated it (#7).

## 0.6.0 - 2026-11-13

- Tray menu: Recordings lists your 8 newest recordings, so you can open an
  older one, not just the latest. It shows when each was recorded and if it
  has a transcript. Other recording... opens any earlier one (#11).

## 0.5.0 - 2026-11-13

- Transcribe a recording: Names from the Outlook meeting are spelled right in
  the transcript. The app keeps the meeting title and the people invited when
  recording starts, and gives them to the transcriber as a hint (#10).
- Transcribe a recording: A long turn is split into paragraphs. A pause of
  2 seconds starts a new one with its own time, so the text is easier to
  scan (#10).
- Transcribe a recording: Transcribing uses half of the PC's processor, so
  the PC stays quick while it runs. It is just as fast as before (#10).

## 0.4.1 - 2026-11-13

- Tray menu: Click the red dot to open the panel. Right-click still opens the
  menu (#9).
- Record a meeting: The panel says plainly what is happening, such as Ready to
  record, with the shortcut below it, and has no empty space beside the
  buttons (#9).
- Transcribe a recording: The Recording saved window shows the meeting name and
  when it was recorded, and keeps no empty gap above its buttons (#9).
- Settings: The folder fits on one line with Browse beside it, Cancel closes
  without saving, and the buttons sit at the bottom right like in other
  Windows apps (#9).

## 0.4.0 - 2026-11-13

- Transcribe a recording: Hide now tucks the window away while transcribing
  goes on, and the tray menu shows how far it has come. The window heading
  says what is new, such as Transcript ready (#8).
- Transcribe a recording: Transcribe again makes a new transcript, and
  Transcribe a recording in the tray menu works for any earlier recording (#8).
- Tray menu: Latest recording opens the recording and its transcript instead
  of the folder, and Help and About are new in the menu (#8).
- Tray menu: The app has its own icon, a red record dot, on the tray, in its
  windows and in its messages (#8).

## 0.3.0 - 2026-11-13

- Transcribe a recording: Click Transcribe when a recording is saved to get it
  as text, made on this PC with WhisperX instead of in Word. Nothing is
  uploaded. Lines are marked Others and Me, and a subtitle file is saved too
  (#7).

## 0.2.1 - 2026-11-13

- Transcribe a recording: The question about uploading to OneDrive now shows on top of
  the Recording saved window, instead of hidden behind it (#6).

## 0.2.0 - 2026-11-12

- Teams calls: When a Teams call starts, the panel offers to record it. Click
  Record or Not now; it never records by itself (#5).
- Teams calls: While classic Outlook is open, recordings are named after the
  meeting that is on now (#5).

## 0.1.2 - 2026-11-12

- Audio backend: Setup now finishes on PCs with .NET Framework 4.8, instead
  of asking you to install it again or staying at Installing (#4).

## 0.1.1 - 2026-11-12

- Record a meeting: The app now starts, and Start records instead of failing
  with an error (#2).

## 0.1.0 - 2026-11-12

- Record a meeting: Record a call to a stereo WAV file, with what you hear on
  the left and your microphone on the right (#1).
- Settings: Choose the recording folder and the keys that start and stop a
  recording (#1).
- Transcribe a recording: Send a saved recording to Word Transcribe to get it as text
  (#1).
- Recovered recordings: Audio from a recording that was cut off is rescued the
  next time the app starts (#1).
- Audio backend: The audio library is downloaded once, checked, and can be
  repaired from the tray menu (#1).
