import Foundation
func now() -> Double {Double(DispatchTime.now().uptimeNanoseconds)/1e6}
@MainActor final class Trace: HeartRenderer, Output {
    let heart = HeartInstallation.make() as! LocalHeart
    var renderIssue: RenderIssue {heart.renderIssue}
    var name="", timed=false, cold=true
    var origin=now(), lastDrain=0.0, count=0, requests=[String]()
    var drain:Task<Void,Never>?
    var ms:Int {Int(now()-origin)}
    func render(_ text:String,voice:String,completion:@escaping @MainActor ([Float]?)->Void) {
        precondition(voice=="af_heart")
        let t=now()
        requests.append(text)
        print("REQUEST",name,ms,text.utf8.count)
        heart.render(text,voice:voice) { [self] pcm in
            let elapsed=now()-t
            if let pcm {
                precondition(pcm.count<=480000 && pcm.allSatisfy{$0.isFinite && abs($0)<=1} && pcm.map(abs).max()!>0.001)
                print("PCM",name,cold ? "cold":"warm",ms,Int(elapsed),Int(heart.synthesisNS/1000000),pcm.count, lastDrain==0 ? -1:Int(now()-lastDrain))
                cold=false
            } else {print("ERROR",name,ms,heart.renderIssue.label); cold=true}
            fflush(stdout)
            completion(pcm)
        }
    }
    func cancel(){heart.cancel();cold=true}
    func stop(){drain?.cancel();drain=nil}
    func system(_ text:String,done:@escaping @MainActor (End)->Void){fatalError("unexpected system request")}
    func play(_ samples:[Float],done:@escaping @MainActor (End)->Void){
        print("PLAY",name,ms,samples.count,lastDrain==0 ? -1:Int(now()-lastDrain));count+=1
        drain=Task { @MainActor in
            if timed {try? await Task.sleep(nanoseconds:UInt64(samples.count)*1000000000/24000)}
            if Task.isCancelled{return}
            self.lastDrain=now()
            done(.drained)
        }
    }
    func verifyEdits() async {
        name="edit"; requests=[];origin=now();lastDrain=0;count=0;timed=false
        var reader=PhraseReader()
        let p=Playback(output:self,heart:self)
        func hold(_ text:String) {for _ in 0..<12 {p.observe(text,reader:&reader)}}
        hold("Bring two cups. Then wait.")
        while !p.idle && ms<15000 {try? await Task.sleep(nanoseconds:10_000_000)}
        precondition(count==2 && p.idle && !p.stopped)
        hold("Bring three cups. Then wait. Go home.")
        hold("Bring three cups. Then wait. Go outside.")
        while !p.idle && ms<25000 {try? await Task.sleep(nanoseconds:10_000_000)}
        precondition(p.idle && !p.stopped && count==4 && requests==["Bring two cups.","Then wait.","Correction: Bring three cups.","Go outside."])
        print("PASS real correction, retained suffix and replacement of queued tail")
    }
    func cancelDuringLookahead() async {
        name="cancel"; requests=[];origin=now();lastDrain=0;count=0;timed=true
        let p=Playback(output:self,heart:self)
        p.enqueue("The path is easy to follow, but it gets muddy after rain.")
        p.enqueue("Take a bottle of water and a light jacket.")
        while requests.count<2 && ms<10000 {try? await Task.sleep(nanoseconds:1_000_000)}
        precondition(count==1 && requests.count==2 && !p.buffered)
        let start=now()
        p.stop()
        print("STOP returned ms",now()-start)
        try? await Task.sleep(nanoseconds:1_500_000_000)
        precondition(p.idle && p.stopped && !p.buffered && count==1 && drain==nil)
        print("PASS stopped during real prefetch, silent sink")
    }
    func run(_ id:String,_ frames:[String],timed:Bool=false) async {
        requests=[];self.timed=timed; name=id;origin=now();lastDrain=0;count=0
        var reader=PhraseReader(),peak=0
        let p=Playback(output:self,heart:self)
        print("CASE",id,timed ? "paced":"accelerated")
        for (idx,f) in frames.enumerated(){
            if p.stopped {break}
            if timed {
                let delay=Double(idx*160)-Double(ms)
                if delay>0 {try? await Task.sleep(nanoseconds:UInt64(delay*1e6))}
            }
            p.observe(f,reader:&reader);peak=max(peak,p.waiting)
        }
        while !p.stopped && !p.idle && ms<110000 {try? await Task.sleep(nanoseconds:10000000)}
        print("END",id,ms,requests.count,count,peak,p.issue ?? "ok")
        fflush(stdout)
        if id=="unsupported" { precondition(p.stopped && count==0 && p.issue != nil) }
        else { precondition(p.idle && !p.stopped && requests.joined(separator:" ")==frames.last! && count==requests.count) }
    }
}
@main struct Readiness {
    @MainActor static func main() async throws {
        let x=Trace()
        let paced = !CommandLine.arguments.contains("--accelerated")
        func hold(_ s:String,_ n:Int=12)->[String]{ Array(repeating:s,count:n) }
        let paragraph="First, open the window and let the morning light into the room. Then move the small blue chair beside the table. If the room is still too dark, turn on the lamp near the door. Please close the window before you leave."

        await x.run("paragraph",hold(paragraph,16),timed:paced)
        x.cancel()
        let tokens=paragraph.split(separator:" ")
        await x.run("growing",tokens.indices.map{tokens.prefix($0+1).joined(separator:" ")}+hold(paragraph),timed:paced)
        x.cancel()
        let text="For a quiet afternoon outside, start at the old stone bridge near the library. Follow the river until you reach the first wooden sign. Turn left there and walk past the small garden behind the school. The path is easy to follow, but it gets muddy after rain. Take a bottle of water and a light jacket. If the gate is closed, use the path on the other side of the pond. You can stop at the bench for a short break before you return. Leave enough time to get home before the sun goes down."
        let words=text.split(separator:" ")
        print("WORDS",words.count)
        await x.run("guide",Array(repeating:text,count:24),timed:paced)
        x.cancel()
        var frames=[String]()
        for n in stride(from:2,through:words.count,by:2) {
            frames += Array(repeating:words.prefix(n).joined(separator:" "),count:2)
        }
        frames += Array(repeating:text,count:14)
        await x.run("guideGrowth",frames,timed:paced)
        x.cancel()
        let burst=(1...12).map{"Step \($0) is ready."}.joined(separator:" ")
        await x.run("burst",hold(burst,20),timed:paced)
        await x.run("signs",hold("Mix salt & pepper. Add 10 % more. Compare 3 - 2 and 4 + 5. Pay $12.50 at 09:30. Use 3.5% and 7/8 of 1,200."))
        await x.run("punctuation",hold("“Wait,” she said. Don't rush — check the well-lit path; then ask: ready?".replacingOccurrences(of:"“",with:"\"").replacingOccurrences(of:"”",with:"\"")))
        await x.verifyEdits()
        await x.cancelDuringLookahead()
        await x.run("unsupported",hold("Smile 🙂 today."))
        x.cancel()
    }
}
