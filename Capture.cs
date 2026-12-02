using System;
using System.IO;
using System.Diagnostics;
using System.Threading;
using System.Collections.Generic;
using NAudio.Wave;
using NAudio.Wave.SampleProviders;
using NAudio.CoreAudioApi;

// The audio one device has delivered and the engine has not written yet (#22). The device runs on
// its own clock and the engine on the PC's, so they drift apart. Instead of filling up and ending
// the recording, it stays in step: when more than a second waits, each read leaves out up to 1% of
// the oldest audio. A PC too busy to read loses what does not fit, never the recording.
public sealed class AudioFeed : IWaveProvider {
 readonly BufferedWaveProvider buffer; readonly int target; readonly int block;
 long dropped, lost; byte[] scratch=new byte[0];
 readonly int bits; readonly bool isFloat; readonly object peakLock=new object(); float peak;
 static readonly Guid FloatFormat=new Guid("00000003-0000-0010-8000-00aa00389b71");
 public AudioFeed(WaveFormat format){
  buffer=new BufferedWaveProvider(format){BufferDuration=TimeSpan.FromSeconds(60),ReadFully=true,DiscardOnBufferOverflow=true};
  target=format.AverageBytesPerSecond; block=format.BlockAlign;
  bits=format.BitsPerSample;
  isFloat=format.Encoding==WaveFormatEncoding.IeeeFloat || (format is WaveFormatExtensible && ((WaveFormatExtensible)format).SubFormat==FloatFormat);
 }
 public WaveFormat WaveFormat {get{return buffer.WaveFormat;}}
 public void Add(byte[] data,int offset,int count){
  int room=buffer.BufferLength-buffer.BufferedBytes;
  if(count>room)Interlocked.Add(ref lost,count-room);
  buffer.AddSamples(data,offset,count);
  float p=Loudest(data,offset,count);
  lock(peakLock){if(p>peak)peak=p;}
 }
 // #24: the loudest sample since the last call, for the panel's bars. Measured as the sound comes
 // in, not as it is written 0.3 s later, so the bars keep up with the call.
 public float TakePeak(){lock(peakLock){float p=peak;peak=0;return p;}}
 float Loudest(byte[] d,int o,int n){
  float p=0,a;int end=o+n;
  if(isFloat && bits==32){for(int i=o;i+3<end;i+=4){a=Math.Abs(BitConverter.ToSingle(d,i));if(a>p)p=a;}}
  else if(bits==16){for(int i=o;i+1<end;i+=2){a=Math.Abs(BitConverter.ToInt16(d,i)/32768f);if(a>p)p=a;}}
  else if(bits==24){for(int i=o;i+2<end;i+=3){a=Math.Abs(((d[i]<<8)|(d[i+1]<<16)|(d[i+2]<<24))/2147483648f);if(a>p)p=a;}}
  else if(bits==32){for(int i=o;i+3<end;i+=4){a=Math.Abs(BitConverter.ToInt32(d,i)/2147483648f);if(a>p)p=a;}}
  return Math.Min(1f,p);
 }
 public int Read(byte[] data,int offset,int count){
  int extra=buffer.BufferedBytes-count-target;
  if(extra>0){
   int skip=Math.Min(extra,count/100);skip-=skip%block;
   if(skip>0){if(scratch.Length<skip)scratch=new byte[skip];buffer.Read(scratch,0,skip);dropped+=skip;}
  }
  return buffer.Read(data,offset,count);
 }
 double Seconds(long bytes){return (double)bytes/buffer.WaveFormat.AverageBytesPerSecond;}
 public double DroppedSeconds {get{return Seconds(Interlocked.Read(ref dropped));}}
 public double LostSeconds {get{return Seconds(Interlocked.Read(ref lost));}}
 public double BufferedSeconds {get{return Seconds(buffer.BufferedBytes);}}
 // For the log: what it took to keep this device in step, or "" when nothing.
 public string Note(string name){
  string text="";
  if(DroppedSeconds>=0.05)text+=string.Format(System.Globalization.CultureInfo.InvariantCulture,"left out {0:0.0} s of {1} to keep it in step with the PC clock",DroppedSeconds,name);
  if(LostSeconds>=0.05)text+=(text==""?"":"; ")+string.Format(System.Globalization.CultureInfo.InvariantCulture,"lost {0:0.0} s of {1} while the PC was too busy",LostSeconds,name);
  return text;
 }
}

public static class CaptureEngine {
 static volatile bool stopping;
 static volatile string failure = "";
 static string stateFile, logFile;
 // The app's log (#21), beside status.ini, in the same form as the app's lines. The app rotates it.
 static void Log(string text) {
  try{
   using(var f=new FileStream(logFile,FileMode.Append,FileAccess.Write,FileShare.ReadWrite|FileShare.Delete)){
    byte[] b=new System.Text.UTF8Encoding(false).GetBytes(DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff",System.Globalization.CultureInfo.InvariantCulture)+" [capture] "+text.Replace("\r"," ").Replace("\n"," ")+"\r\n");
    f.Write(b,0,b.Length);
   }
  }catch{}
 }
 static string Name(MMDevice d){try{return d.FriendlyName;}catch{return "(unknown device)";}}
 static void Status(string state, string detail) {
  Log(state+": "+detail);
  string text="[Capture]\r\nState="+state+"\r\nDetail="+detail.Replace("\r"," ").Replace("\n"," ")+"\r\n";
  string tmp=stateFile+".tmp"; File.WriteAllText(tmp,text,System.Text.Encoding.Unicode);
  if(File.Exists(stateFile)) File.Replace(tmp,stateFile,null); else File.Move(tmp,stateFile);
 }
 sealed class Mono : ISampleProvider {
  ISampleProvider source; float[] scratch=new float[0];
  public Mono(ISampleProvider s){source=s;WaveFormat=WaveFormat.CreateIeeeFloatWaveFormat(s.WaveFormat.SampleRate,1);}
  public WaveFormat WaveFormat {get;private set;}
  public int Read(float[] b,int o,int n){int ch=source.WaveFormat.Channels; if(scratch.Length<n*ch)scratch=new float[n*ch]; int got=source.Read(scratch,0,n*ch)/ch; for(int i=0;i<got;i++){float sum=0;for(int c=0;c<ch;c++)sum+=scratch[i*ch+c];b[o+i]=sum/ch;}return got;}
 }
 static ISampleProvider Provider(AudioFeed b){return new WdlResamplingSampleProvider(new Mono(b.ToSampleProvider()),48000);}
 // One active speaker or headset (#13). Others is the mix of all of them, because Teams may play
 // the call on any of them, not only on the Windows default communication device.
 // What a speaker plays, delivered each time Windows has a new piece (about every 10 ms) instead
 // of every 50 ms, so the panel's bars keep up (#24). The 100 ms buffer stays, so a busy PC does
 // not lose audio.
 sealed class Loopback : WasapiCapture {
  public Loopback(MMDevice d):base(d,true,100){}
  protected override AudioClientStreamFlags GetAudioClientStreamFlags(){return AudioClientStreamFlags.Loopback|base.GetAudioClientStreamFlags();}
 }
 sealed class Output {
  public MMDevice Device; public WasapiCapture Capture; public AudioFeed Feed; public ISampleProvider Samples; public volatile bool Gone; public bool Logged;
 }
 // Others (#36): only the speakers chosen in Settings, or every speaker and headset that is on
 // when none is chosen or the chosen ones are not connected.
 static List<Output> OpenOutputs(MMDeviceEnumerator devices,string chosen){
  var outs=new List<Output>();
  var active=new List<MMDevice>();
  foreach(var d in devices.EnumerateAudioEndPoints(DataFlow.Render,DeviceState.Active))active.Add(d);
  bool only=!string.IsNullOrEmpty(chosen) && active.Exists(d=>d.ID==chosen);
  if(!string.IsNullOrEmpty(chosen) && !only)Log("The chosen speakers are not connected, so every speaker is recorded");
  foreach(var d in active){
   if(only && d.ID!=chosen){d.Dispose();continue;}
   var o=new Output{Device=d};
   try{
    o.Capture=new Loopback(d);
    var feed=o.Feed=new AudioFeed(o.Capture.WaveFormat);
    o.Capture.DataAvailable+=(s,e)=>feed.Add(e.Buffer,0,e.BytesRecorded);
    // A speaker that drops out (a headset going to sleep) leaves the others recording.
    o.Capture.RecordingStopped+=(s,e)=>{if(!stopping)o.Gone=true;};
    o.Samples=Provider(feed);
    outs.Add(o);
   }catch(Exception ex){Log("Cannot record from "+Name(d)+": "+ex.Message);try{if(o.Capture!=null)o.Capture.Dispose();}catch{} d.Dispose();}
  }
  return outs;
 }
 // The microphone for Me (#14): the one chosen in Settings, or the Windows default when it is not
 // there. If it drops out during a recording, the Windows default takes over instead of stopping.
 sealed class Mic {
  public MMDevice Device; public WasapiCapture Capture; public AudioFeed Feed; public ISampleProvider Samples; public volatile bool Gone;
 }
 static MMDevice PickMic(MMDeviceEnumerator devices,string id,string notId){
  if(!string.IsNullOrEmpty(id)){
   try{var d=devices.GetDevice(id);if(d.State==DeviceState.Active)return d;d.Dispose();}catch{}
  }
  try{var d=devices.GetDefaultAudioEndpoint(DataFlow.Capture,Role.Communications);if(d.State==DeviceState.Active && d.ID!=notId)return d;d.Dispose();}catch{}
  // Windows may still name the one that just dropped out as default: take any other one.
  try{foreach(var d in devices.EnumerateAudioEndPoints(DataFlow.Capture,DeviceState.Active)){if(d.ID!=notId)return d;d.Dispose();}}catch{}
  return null;
 }
 static void ReadMic(Mic m,float[] right,int n){if(m==null)Array.Clear(right,0,n);else m.Samples.Read(right,0,n);}
 static bool Active(MMDevice d){try{return d.State==DeviceState.Active;}catch{return false;}}
 static Mic OpenMic(MMDevice d){
  var m=new Mic{Device=d};
  m.Capture=new WasapiCapture(d,true,100);   // each new piece at once, like Loopback (#24)
  var feed=m.Feed=new AudioFeed(m.Capture.WaveFormat);
  m.Capture.DataAvailable+=(s,e)=>feed.Add(e.Buffer,0,e.BytesRecorded);
  m.Capture.RecordingStopped+=(s,e)=>{if(!stopping)m.Gone=true;};
  m.Samples=Provider(feed);
  return m;
 }
 static void CloseMic(Mic m){
  if(m==null)return;
  string note=m.Feed.Note("microphone "+Name(m.Device));if(note!="")Log("Kept recording: "+note);
  try{m.Capture.StopRecording();}catch{}
  try{m.Capture.Dispose();}catch{}
  try{m.Device.Dispose();}catch{}
 }
 static void Header(FileStream f,long bytes){
  long pos=f.Position; f.Position=0;
  using(var w=new BinaryWriter(f,System.Text.Encoding.ASCII,true)){
   w.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));w.Write((uint)(36+bytes));w.Write(System.Text.Encoding.ASCII.GetBytes("WAVEfmt "));
   w.Write(16);w.Write((short)1);w.Write((short)2);w.Write(48000);w.Write(192000);w.Write((short)4);w.Write((short)16);
   w.Write(System.Text.Encoding.ASCII.GetBytes("data"));w.Write((uint)bytes);
  } f.Position=Math.Max(44,pos);f.Flush(true);
 }
 // Others = the sum of every speaker. Each one is read every time, also after it is gone, so all
 // keep the same pace; a gone one gives silence.
 static void Mix(List<Output> outs,float[] left,float[] one,int n){
  Array.Clear(left,0,n);
  foreach(var o in outs){o.Samples.Read(one,0,n);for(int i=0;i<n;i++)left[i]+=one[i];}
 }
 // #24: how loud Others and Me are just now, for the panel's bars, from what goes into the file.
 // 0-100 over -60..0 dB, so speech fills most of a bar and room noise stays near 0.
 static int Level(float peak){if(peak<=0.001f)return 0;return (int)Math.Max(0,Math.Min(100,Math.Round((20*Math.Log10(peak)+60)/60*100)));}
 // "<others> <me>" at a fixed width, rewritten in place every 50 ms, so a read never sees half a
 // line. Each value is the loudest of the last 50 ms; the app reads it as often.
 static void WriteLevels(FileStream f,float others,float me){
  if(f==null)return;
  try{byte[] b=System.Text.Encoding.ASCII.GetBytes(string.Format("{0,3} {1,3}",Level(others),Level(me)));f.Position=0;f.Write(b,0,b.Length);f.Flush();}catch{}
 }
 public static void Run(string output,string status,string stop,int parent){Run(output,status,stop,parent,"");}
 public static void Run(string output,string status,string stop,int parent,string micId){Run(output,status,stop,parent,micId,"");}
 public static void Run(string output,string status,string stop,int parent,string micId,string speakersId){Run(output,status,stop,parent,micId,speakersId,false);}
 // onlyMe (#39): the microphone only; the left channel (Others) is written as silence.
 public static void Run(string output,string status,string stop,int parent,string micId,string speakersId,bool onlyMe){
  stateFile=status; stopping=false; failure="";
  logFile=Path.Combine(Path.GetDirectoryName(Path.GetFullPath(status)),"MeetingRecorder.log");
  Mic mic=null;List<Output> outs=new List<Output>();MMDeviceEnumerator devices=null;
  FileStream file=null,levels=null; long bytes=0; bool started=false; Stopwatch clock=new Stopwatch();
  string levelFile=status+".levels";
  try{
   devices=new MMDeviceEnumerator();
   var md=PickMic(devices,micId,null);
   if(md==null)throw new Exception("No microphone is on. Turn one on and try again.");
   if(!string.IsNullOrEmpty(micId) && md.ID!=micId)Log("The chosen microphone is not connected, so "+Name(md)+" records you");
   mic=OpenMic(md);
   if(onlyMe)Log("Only me: the speakers are not recorded");
   else outs=OpenOutputs(devices,speakersId);
   if(!onlyMe && outs.Count==0)throw new Exception("No speaker or headset is on. Turn one on and try again.");
   file=new FileStream(output,FileMode.CreateNew,FileAccess.ReadWrite,FileShare.Read);Header(file,0);
   mic.Capture.StartRecording();
   foreach(var o in outs){try{o.Capture.StartRecording();}catch{o.Gone=true;}}
   var startup=Stopwatch.StartNew();
   while(mic.Capture.CaptureState!=CaptureState.Capturing || outs.Exists(o=>!o.Gone && o.Capture.CaptureState!=CaptureState.Capturing)){
    if(failure!="")throw new Exception(failure);
    if(startup.ElapsedMilliseconds>5000){
     if(mic.Capture.CaptureState!=CaptureState.Capturing)throw new Exception("Capture did not confirm startup.");
     foreach(var o in outs)if(o.Capture.CaptureState!=CaptureState.Capturing)o.Gone=true;
    }
    Thread.Sleep(10);
   }
   if(!onlyMe && outs.TrueForAll(o=>o.Gone))throw new Exception("Capture did not confirm startup.");
   var names=new List<string>();foreach(var o in outs)if(!o.Gone)names.Add(o.Device.FriendlyName);
   string speakers=onlyMe?"only me":string.Join(", ",names.ToArray());
   started=true;clock.Start();Status("Recording",mic.Device.FriendlyName+" / "+speakers);
   float[] left=new float[4800],right=new float[4800],one=new float[4800];byte[] pcm=new byte[19200];long frames=0;long checkpoint=0;
   try{levels=new FileStream(levelFile,FileMode.Create,FileAccess.Write,FileShare.ReadWrite|FileShare.Delete);}catch(Exception ex){Log("No sound levels for the panel: "+ex.Message);}
   long levelTick=0;
   Stopwatch noMic=null,lastTry=null; string goneId=null;
   while(!File.Exists(stop)){
    if(failure!="")throw new Exception(failure);
    try{if(Process.GetProcessById(parent).HasExited)throw new Exception();}catch{failure="Controller exited; audio preserved.";break;}
    // The microphone dropped out: Me stays silent until the Windows default takes over (#14).
    if(mic!=null && (mic.Gone || !Active(mic.Device))){Log("Microphone "+Name(mic.Device)+" dropped out");goneId=mic.Device.ID;CloseMic(mic);mic=null;noMic=Stopwatch.StartNew();lastTry=null;}
    if(mic==null && (lastTry==null || lastTry.ElapsedMilliseconds>=500)){
     lastTry=Stopwatch.StartNew();
     var d=PickMic(devices,null,goneId);
     if(d!=null){try{mic=OpenMic(d);mic.Capture.StartRecording();Status("Recording",d.FriendlyName+" / "+speakers);}catch(Exception ex){Log("Cannot record from "+Name(d)+": "+ex.Message);CloseMic(mic);mic=null;}}
     else if(noMic.Elapsed.TotalSeconds>=30)throw new Exception("The microphone disconnected.");
    }
    foreach(var o in outs){
     if(!Active(o.Device))o.Gone=true;
     if(o.Gone && !o.Logged){o.Logged=true;Log("Speaker or headset "+Name(o.Device)+" stopped; recording goes on from the others");}
    }
    if(!onlyMe && outs.TrueForAll(o=>o.Gone))throw new Exception("An audio device disconnected.");
    // A file holds 5 hours (classic WAV stays under 4 GB). This part ends as saved; the app starts
    // the next part when the session is kept going (#40).
    if(clock.Elapsed.TotalHours>=5){Log("Five hours, the most one file holds: this part ends here");break;}
    if(clock.ElapsedMilliseconds-levelTick>=25){
     float othersNow=0;foreach(var o in outs)othersNow=Math.Max(othersNow,o.Feed.TakePeak());
     float meNow=mic==null?0:mic.Feed.TakePeak();
     WriteLevels(levels,othersNow,meNow);levelTick=clock.ElapsedMilliseconds;
    }
    // Clock-paced output keeps silence in the file. Device-clock drift remains a validation gate.
    long target=(long)(Math.Max(0,clock.Elapsed.TotalSeconds-0.30)*48000);
    int n=(int)Math.Min(4800,target-frames);
    if(n<=0){Thread.Sleep(10);continue;}
    Mix(outs,left,one,n);ReadMic(mic,right,n);
    for(int i=0;i<n;i++){
     short l=(short)(Math.Max(-1,Math.Min(1,left[i]))*32767);short r=(short)(Math.Max(-1,Math.Min(1,right[i]))*32767);
     pcm[i*4]=(byte)l;pcm[i*4+1]=(byte)(l>>8);pcm[i*4+2]=(byte)r;pcm[i*4+3]=(byte)(r>>8);
    }
    file.Write(pcm,0,n*4);bytes+=n*4;frames+=n;
    if(clock.ElapsedMilliseconds-checkpoint>=1000){Header(file,bytes);checkpoint=clock.ElapsedMilliseconds;}
   }
   clock.Stop();
   Log((failure==""?"Stop asked":"Stopping: "+failure)+" after "+clock.Elapsed.ToString(@"hh\:mm\:ss"));
   stopping=true;if(mic!=null){try{mic.Capture.StopRecording();}catch{}}foreach(var o in outs){try{o.Capture.StopRecording();}catch{}}
   var drain=Stopwatch.StartNew();while(((mic!=null && mic.Capture.CaptureState!=CaptureState.Stopped) || outs.Exists(o=>o.Capture.CaptureState!=CaptureState.Stopped))&&drain.ElapsedMilliseconds<3000)Thread.Sleep(10);
   // Drain queued audio up to elapsed capture duration, preserving the latency tail.
   long remaining=(long)(clock.Elapsed.TotalSeconds*48000)-frames;
   while(remaining>0){int n=(int)Math.Min(4800,remaining);Mix(outs,left,one,n);ReadMic(mic,right,n);
    for(int i=0;i<n;i++){short l=(short)(Math.Max(-1,Math.Min(1,left[i]))*32767);short r=(short)(Math.Max(-1,Math.Min(1,right[i]))*32767);pcm[i*4]=(byte)l;pcm[i*4+1]=(byte)(l>>8);pcm[i*4+2]=(byte)r;pcm[i*4+3]=(byte)(r>>8);}file.Write(pcm,0,n*4);bytes+=n*4;remaining-=n;}
  }catch(Exception ex){failure=ex.Message;}
  finally{
   stopping=true;
   if(levels!=null){try{levels.Dispose();}catch{}}
   try{File.Delete(levelFile);}catch{}
   CloseMic(mic);
   foreach(var o in outs){string note=o.Feed.Note(Name(o.Device));if(note!="")Log("Kept recording: "+note);try{o.Capture.Dispose();}catch{} try{o.Device.Dispose();}catch{}}
   try{if(file!=null){Header(file,bytes);file.Dispose();}}catch(Exception ex){failure="Write/finalization failed: "+ex.Message;try{file.Dispose();}catch{}}
   if(devices!=null)devices.Dispose();
  }
  try{
   if(!started || bytes==0){Status("Error",failure==""?"No audio saved.":failure);return;}
   using(var check=new WaveFileReader(output)){if(check.Length!=bytes || check.WaveFormat.Channels!=2)throw new Exception("WAV validation failed.");}
   string final=output.Replace(".partial.wav",failure==""?".wav":" - Incomplete.wav");File.Move(output,final);
   Status(failure==""?"Saved":"Incomplete",final+(failure==""?"":" | "+failure));
  }catch(Exception ex){Status("Error","Recovery audio remains at "+output+" | "+ex.Message);}
 }
}
