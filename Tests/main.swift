import Foundation

@MainActor final class Trial {
    let f=Fake()
    lazy var p=Playback(output:f,heart:f)
    var reader=PhraseReader()
    func show(_ text:String,_ n:Int=12){
        for _ in 0..<n {p.observe(text,reader:&reader)}
    }
    func drain(_ expected:[String]){
        var i=f.audio.count
        while !p.idle && !p.stopped {
            precondition(i<expected.count && f.renders.count>i,"i=\(i) expected=\(expected.count) actual=\(f.requests.prefix(8))")
            f.renders[i]([0.5])
            f.audio[i](.drained);i+=1
        }
        precondition(!p.stopped && f.spoken.isEmpty && f.requests==expected,"unexpected \(f.requests.prefix(6))")
    }
}
MainActor.assumeIsolated {
    let wav=wave([-1,0,1])
    precondition(wav.count==50 && Array(wav[24..<28])==[192,93,0,0])
    precondition(Array(wav.suffix(6))==[1,128,0,0,255,127])
    for (frames,expected) in [
        ([("Please open the win",7),("Please open the window.",12)],["Please open the window."]),
        ([("First take the red path.",1),("Then follow the river.",12)],["First take the red path.","Then follow the river."]),
        ([("Open the gate.",12),("",3),("Open the gate.",12)],["Open the gate.","Open the gate."]),
        ([("Go now. Go now. Then wait.",25)],["Go now.","Go now.","Then wait."]),
        ([("Take the path. Go now.",12),("Go now. Then wait.",12)],["Take the path.","Go now.","Then wait."]),
        ([("Mix salt & pepper. Add 10 % more. Compare 3 - 2 and 4 + 5.",12)],["Mix salt & pepper.","Add 10 % more.","Compare 3 - 2 and 4 + 5."]),
        ([("• Ａ lantern glows beside the river .",12)],["A lantern glows beside the river."])
    ] {
        let t=Trial(); for (s,n) in frames {t.show(s,n)}; t.drain(expected)
    }
    print("PASS quiet tail, scroll, overlap, deliberate repeats, signs and OCR spacing")
    for (a,b) in [("Bring two cups.","Bring three cups."),("Open the green gate now.","Please open that green gate now."),("Please open the win","Please open the window.")] {
        let t=Trial();t.show(a);t.show(b)
        precondition(t.f.requests==[a,b])
        t.f.renders[0]([0.5]);precondition(t.f.audio.isEmpty)
        t.f.renders[1]([0.5]);t.f.audio[0](.drained);precondition(t.p.idle)
        let u=Trial();u.show(a);u.drain([a]);u.show(b);u.drain([a,"Correction: "+b])
    }
    do {
        let t=Trial();t.show("Bring two cups. Then wait.");t.drain(["Bring two cups.","Then wait."])
        t.show("Bring three cups. Then wait. Go home.")
        t.show("Bring three cups. Then wait. Go outside.")
        t.drain(["Bring two cups.","Then wait.","Correction: Bring three cups.","Go outside."])
    }
    print("PASS queued replacement, stale renders, spoken corrections and unchanged suffix")
    for n in [12,1000] {
        let t=Trial(),lines=(1...n).map{"Step \($0) is ready."}
        t.show(lines.joined(separator:" "),2)
        precondition(t.p.waiting==n && t.f.requests.count==1)
        t.drain(lines)
        print("PASS burst FIFO",n)
    }
    do {
        let t=Trial(),lines=(1...120).map{"Step \($0) is ready."}
        var text=""
        for line in lines {for word in line.split(separator:" "){text+=" "+word;t.show(text,1)}}
        t.show(text);t.drain(lines)
        print("PASS 480 growing words")
    }
    for when in 0...2 {
        let t=Trial();t.show("One. Two. Three.")
        if when>=1 {t.f.renders[0]([0.5]);precondition(t.f.requests.count==2 && t.f.audio.count==1)}
        if when==2 {t.f.renders[1]([0.5]);precondition(t.p.buffered && t.f.audio.count==1 && t.f.requests.count==2)}
        t.p.stop();t.p.resume();t.show("Later.")
        for r in t.f.renders {r([0.5])};for a in t.f.audio {a(.drained)}
        precondition(t.p.stopped && t.p.idle && !t.p.buffered && t.f.audio.count==(when==0 ? 0:1) && t.f.cancels==1 && t.f.stops==1)
    }
    do {
        let t=Trial();t.show("One. Two. Three.");t.f.renders[0]([0.5]);t.f.renders[1]([0.5])
        t.show("One. Four. Three.");precondition(!t.p.buffered)
        t.f.audio[0](.drained);t.f.renders[2]([0.5]);t.f.audio[1](.drained);t.f.renders[3]([0.5]);t.f.audio[2](.drained)
        precondition(t.p.idle && t.f.requests==["One.","Two.","Four.","Three."])
    }
    for i in 0...5 {
        let t=Trial();t.show("One. PrivateCanarySynthetic. Three.");t.f.renders[0]([0.5])
        switch i {
        case 0:t.p.expireRender()
        case 1:t.f.renders[1](nil)
        case 2:t.f.renders[1]([Float.nan])
        case 3:t.f.renders[1]([0])
        case 4:t.p.expirePlay()
        default:t.f.audio[0](.interrupted)
        }
        if i<4 {precondition(!t.p.stopped);t.f.audio[0](.drained)}
        t.f.renders[1]([0.5])
        precondition(t.p.stopped && t.p.issue != nil && !t.p.status.contains("Canary") && t.f.audio.count==1 && t.f.spoken.isEmpty)
    }
    do {
        let t=Trial();t.f.renderIssue = .length;t.show("One two three four.")
        t.f.renders[0](nil);t.f.renders[1]([0.5]);t.f.renders[2]([0.5]);t.f.audio[0](.drained);t.f.audio[1](.drained)
        precondition(t.p.idle && t.f.requests.dropFirst()==["One two","three four."])
    }
    print("PASS prebuffer bound, stale cancellation, edit, timeouts, failure, split retry and no fallback")
    do {
        let plain = "A lantern glows beside the river."
        let growth = ["", "A", "A lant", "A lantern glows", "A lantern glows be",
                      "A lantern glows beside the", "A lantern glows beside the ri"]
        let noisy = "• A\u{A0}lan\u{AD}tern glows\nbeside the river 。│"
        let fixtures:[(String,String)] = [
            ("clean",plain), ("incremental",plain), ("bullet","• "+plain),
            ("edge-bar",plain+"|"), ("line-wrap",noisy),
            ("brackets","["+plain+"]"), ("quotes","“"+plain+"”"),
            ("width","Ａ ｌａｎｔｅｒｎ ｇｌｏｗｓ ｂｅｓｉｄｅ ｔｈｅ ｒｉｖｅｒ．"),
            ("invisible","\u{FEFF}A lan\u{200B}tern glows beside the ri\u{2060}ver."),
            ("fluctuation",noisy), ("unpunctuated",String(plain.dropLast()))
        ]

        for (name,frame) in fixtures {
            let t=Trial()
            if name=="incremental" {for v in growth {t.show(v,1)}}
            for i in 0..<12 {t.show(name=="fluctuation" && i%2==1 ? plain:frame,1)}
            let normalized=FrameText.normalize(frame)
            precondition(normalized.trimmingCharacters(in:CharacterSet(charactersIn:"[]\""))==(name=="unpunctuated" ? frame:plain))
            t.drain([normalized])
        }
        print("PASS 11 prior OCR-like fixtures")
    }
    do {
        let t=Trial();t.show("One. Two. Three.")
        t.f.renders[0]([0.5]);t.f.renders[1]([0.5])
        t.p.pause();t.f.audio[0](.drained)
        precondition(!t.p.buffered && t.p.waiting==3)
        t.p.resume()
        for i in 2...4 {t.f.renders[i]([0.5]);t.f.audio[i-1](.drained)}
        precondition(t.p.idle && t.f.requests==["One.","Two.","One.","Two.","Three."])
    }
    for end in [End.rejected,.decodeError,.prepareError,.interrupted] {
        let t=Trial();t.show("One. Two.")
        t.f.renders[0]([0.5]);t.f.renders[1]([0.5])
        t.f.audio[0](end);t.f.audio[0](.drained)
        precondition(t.p.stopped && t.p.idle && t.f.spoken.isEmpty && t.f.audio.count==1 && !t.p.buffered)
    }
    do {
        let t=Trial();t.show("Open the gate.");t.show("Noise",1);t.show("Open the gate.")
        t.show("",2);t.show("Open the gate.");t.drain(["Open the gate."])
        let u=Trial();u.show("Bring two cups.");u.f.renders[0]([0.5]);u.show("Bring three cups.")
        u.f.renders[1]([0.5]);u.f.audio[0](.drained);u.f.audio[1](.drained)
        precondition(u.p.idle && u.f.requests==["Bring two cups.","Correction: Bring three cups."])
    }
    do {
        let t=Trial()
        t.show("Ready. "+String(repeating:"b",count:520)+". End.")
        t.f.renders[0]([0.5]);precondition(!t.p.stopped)
        t.f.audio[0](.drained)
        precondition(t.p.issue=="Input too long" && t.p.stopped && t.f.spoken.isEmpty)
    }
    print("PASS pause with queued audio, player errors, transient noise, active correction and oversized token")

    do {
        let complete="The first test sounded very good and the second test was a success."
        for n in [0,1,7,11] {
            let t=Trial()
            t.show("The first test soun",n);t.show(complete);t.drain([complete])
        }
        for (partial,full) in [("It soun","It sounded good."),("It was a suc","It was a success."),("The road was une","The road was uneven.")]{
            let t=Trial();t.show(partial,11);t.show(full);t.drain([full])
            let u=Trial();u.show(partial,12);u.drain([partial]);u.show(full);u.drain([partial,"Correction: "+full])
        }
        precondition(FrameText.normalize("It was a suc\u{AD}\ncess.")=="It was a success.")
        precondition(FrameText.normalize("3 -\n2")=="3 - 2")
        precondition(FrameText.normalize("une ven")=="une ven")
        let t=Trial(),a="The wooden bridge was long and narrow,",b="but the path was easy to follow on a quiet morning."
        t.show(a+" "+b);t.drain([a,b])
        print("PASS final fragments, delayed corrections, soft line break, 13-word context and clause boundary")
    }
    for n in [17,18,19,20,31,32,33,50,81,200] {
        let t=Trial(),words=(1...n).map{"w\($0)"}
        for i in words.indices {t.show(words.prefix(i+1).joined(separator:" "),2)}
        if n>=50 {precondition(t.p.waiting>=2)}
        t.show(words.joined(separator:" ")+".")
        var i=0
        while !t.p.idle {
            t.f.renders[i]([0.5]);t.f.audio[i](.drained);i+=1
        }
        precondition(t.f.requests.joined(separator:" ")==words.joined(separator:" ")+"." && t.f.spoken.isEmpty)
        precondition(t.f.requests.allSatisfy{(4...16).contains($0.split(separator:" ").count)})
    }
    print("PASS growing punctuation-free spans 17–200 words, no stranded one-word tail")
}
