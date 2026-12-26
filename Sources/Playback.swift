import Foundation

// Return one complete, normalized mono phrase. Never block the main actor.
// cancel() invalidates work immediately, even if inference is still unwinding.
@MainActor protocol HeartRenderer: AnyObject {
    var renderIssue: RenderIssue { get }
    func render(_ text: String, voice: String, completion: @escaping @MainActor ([Float]?) -> Void)
    func cancel()
}
enum RenderIssue: UInt64 {
    case unavailable=0, input=1, symbols=2, length=3, inference=4, waveform=5, noWords=6, vocabulary=7, pronunciation=8, script=9, format=10
    var label: String {
        switch self {
        case .unavailable: return "Worker or pipe failure"
        case .input: return "Invalid input"
        case .symbols: return "Unsupported symbol"
        case .noWords: return "No readable words"
        case .vocabulary: return "Phoneme unavailable"
        case .pronunciation: return "Pronunciation failed"
        case .script: return "Unsupported letter"
        case .format: return "Unsupported format"
        case .length: return "Pronunciation too long"
        case .inference: return "Model inference failed"
        case .waveform: return "Invalid waveform"
        }
    }
}
extension HeartRenderer { var renderIssue: RenderIssue { .unavailable } }
enum End { case drained, rejected, interrupted, decodeError, prepareError }
@MainActor protocol Output: AnyObject {
    func system(_ text: String, done: @escaping @MainActor (End) -> Void)
    func play(_ samples: [Float], done: @escaping @MainActor (End) -> Void)
    func stop()
}

// The head is either being synthesized or ready. Only active is playing.
// The rest of the spool is plain in-memory text. Tickets for the two lanes
// are independent so preparing a successor never invalidates a drain.
@MainActor final class Playback {
    static let rate=24000, maxFrames=480000
    private struct Unit: Equatable {
        let text:String
        let doc:Int
        let end:Int
    }
    private let output:Output
    private let renderer:HeartRenderer?
    private var pending=ArraySlice<Unit>()
    private var active:Unit?
    private var ready:[Float]?
    private var rendering=false, pumping=false, paused=false
    private var renderID=0, playID=0
    private var renderTimer:Task<Void,Never>?, playTimer:Task<Void,Never>?
    private var deferred:String?
    private var doc = -1, frontier=0
    private var snapshot=[String]()
    private(set) var stopped=false
    private(set) var issue:String?
    private(set) var notice:String?
    var onFailure:()->Void = {}
    var waiting:Int {pending.count}
    var idle:Bool {active==nil && pending.isEmpty}
    var buffered:Bool {ready != nil}
    var status:String {
        let engine=renderer==nil ? "System":"Heart"
        let state=active != nil ? "reading" : (rendering ? "buffering":"waiting")
        let detail=issue ?? notice ?? (ready != nil ? "Next phrase ready" : "")
        return "\(engine) · \(state) · \(waiting) queued\n\(detail)"
    }
    init(output:Output,heart:HeartRenderer?=nil){self.output=output;renderer=heart}
    func observe(_ frame:String,reader:inout PhraseReader) {
        guard !paused && !stopped else{return}
        for revision in reader.sample(frame) {apply(revision)}
        if let n=reader.notice, notice==nil {notice=n}
    }
    // Unchanged scheduled phrases keep their buffers. For an edit to text
    // already started, mark a targeted correction and preserve following text.
    private func apply(_ revision:Revision) {
        guard !stopped else{return}
        let words=revision.words
        if revision.document != doc {
            doc=revision.document; frontier=revision.skip; snapshot=Array(words.prefix(frontier))
        }
        let common=PhraseReader.common(snapshot,words)
        let oldHead=pending.first
        var start=snapshot.count
        
        if common<snapshot.count {
            while let last=pending.last, last.doc==doc && last.end>common {pending.removeLast()}
            start=max(frontier,pending.last.flatMap{$0.doc==doc ? $0.end:nil} ?? 0)
            if common<frontier {
                // Map a shared suffix across insertions/deletions. Do not
                // re-read unchanged later sentences that have already played.
                // Align the end of the started span anywhere in the new
                // frame. An appended sentence must not hide a shared tail.
                var suffix=0, mapped=words.count
                for k in common..<words.count where words[k]==snapshot[frontier-1] {
                    var n=0
                    while n<min(frontier,k+1)-common && n<64 &&
                            snapshot[frontier-1-n]==words[k-n] {n+=1}
                    if n>suffix {suffix=n; mapped=k+1}
                }
                while suffix<min(frontier,mapped)-common &&
                    snapshot[frontier-1-suffix]==words[mapped-1-suffix] {suffix+=1}
                let newEnd=mapped-suffix
                let from=(words.prefix(common).lastIndex(where:PhraseReader.terminal).map{$0+1} ?? 0)
                let stopAt=words.dropFirst(newEnd).firstIndex(where:PhraseReader.terminal).map{$0+1} ?? mapped
                let until=min(mapped,newEnd==common && from==common ? common : newEnd>0 && PhraseReader.terminal(words[newEnd-1]) ? newEnd : stopAt)
                if from<until {
                    append(words,from:from,to:until,prefix:"Correction: ")
                } else {
                    pending.append(Unit(text:"Correction: previous text removed.",doc:doc,end:mapped))
                }
                frontier=mapped
                start=mapped
                notice="Correction to earlier text."
            } else {notice="Queued text updated."}
        }
        snapshot=words
        append(words,from:start,to:words.count,prefix:"")
        if oldHead != nil && oldHead != pending.first {invalidateRender()}
        pump()
    }
    private func append(_ words:[String],from:Int,to:Int,prefix:String) {
        var i=from
        while i<to {
            var j=i, line=i==from ? prefix:""
            // Keep modest complete sentences together. For a longer span,
            // prefer a clause boundary and avoid stranding a one-word tail.
            let limit=min(to,i+16)
            var cut=limit
            if limit<to && !words[i..<limit].contains(where:PhraseReader.terminal) {
                let upper=min(limit,to-4)
                cut=upper
                for k in stride(from:upper,through:i+7,by:-1) {
                    if let c=words[k-1].last, ",;:—".contains(c) {cut=k;break}
                    if ["and","but","because","while","although"].contains(words[k].lowercased()) {cut=k;break}
                }
            }
            while j<cut {
                let w=words[j]
                if j>i && line.utf8.count+w.utf8.count+1>300 {break}
                if !line.isEmpty && !line.hasSuffix(" "){line+=" "}
                line+=w;j+=1
                if PhraseReader.terminal(w) {break}
            }
            pending.append(Unit(text:line,doc:doc,end:j)); i=j
        }
    }
    func enqueue(_ text:String) {
        guard !stopped && !paused && !text.isEmpty else{return}
        pending.append(Unit(text:text,doc:-2,end:0));pump()
    }
    private func invalidateRender() {
        renderID+=1;renderTimer?.cancel();renderTimer=nil
        rendering=false;ready=nil;deferred=nil
        renderer?.cancel()
    }
    private func invalidatePlay() {
        playID+=1;playTimer?.cancel();playTimer=nil
        active=nil;output.stop()
    }
    private func divide(_ head:Unit)->Bool {
        let tokens=head.text.split(separator:" ")
        guard tokens.count>1 else{return false}
        let n=tokens.count/2
        let right=Unit(text:tokens.dropFirst(n).joined(separator:" "),doc:head.doc,end:head.end)
        let left=Unit(text:tokens.prefix(n).joined(separator:" "),doc:head.doc,end:max(0,head.end-(tokens.count-n)))
        pending.replaceSubrange(pending.startIndex...pending.startIndex,with:[left,right])
        return true
    }
    private func pump(){
        guard !pumping && !stopped && !paused else{return}
        pumping=true
        defer {pumping=false}
        while !paused && !stopped, let head=pending.first {
            if let error=deferred {
                if active==nil {fail(error)}
                return
            }
            if head.text.utf8.count>512 {deferred="Input too long";continue}
            if let renderer,ready==nil {
                if rendering {return}
                rendering=true;renderID+=1
                let id=renderID
                renderTimer=Task { [weak self] in
                    do {try await Task.sleep(nanoseconds:10_000_000_000)} catch{return}
                    self?.renderExpired(id)
                }
                renderer.render(head.text,voice:"af_heart"){[weak self] pcm in
                    guard let self,self.renderID==id,self.rendering else{return}
                    self.renderID+=1;self.renderTimer?.cancel();self.renderTimer=nil
                    self.rendering=false
                    if let pcm,!pcm.isEmpty,pcm.count<=Self.maxFrames,
                       pcm.allSatisfy({$0.isFinite && abs($0)<=1}),pcm.contains(where:{abs($0)>0.0001}) {
                        self.ready=pcm
                    } else if pcm==nil && [.length,.waveform].contains(renderer.renderIssue) && self.divide(head) {
                        self.notice="Split long phrase."
                    } else {self.deferred=pcm==nil ? renderer.renderIssue.label:"Invalid PCM"}
                    self.pump()
                }
                if rendering {return}
                continue
            }
            if active != nil {return}
            let pcm=ready;ready=nil
            active=pending.removeFirst()
            if pending.isEmpty {pending=[]}
            else if pending.startIndex>=256 && pending.startIndex>=pending.count {pending=ArraySlice(Array(pending))}
            if head.doc==doc {frontier=max(frontier,head.end)}
            playID+=1
            let id=playID, seconds:UInt64=pcm==nil ? 60:25
            playTimer=Task { [weak self] in
                do {try await Task.sleep(nanoseconds:seconds*1_000_000_000)} catch{return}
                self?.playExpired(id)
            }
            let done:@MainActor (End)->Void = { [weak self] result in
                guard let self,self.playID==id,self.active != nil else{return}
                self.playID+=1;self.playTimer?.cancel();self.playTimer=nil
                self.active=nil
                switch result {
                case .drained:self.pump()
                case .interrupted:self.fail("Audio interrupted")
                case .decodeError:self.fail("Audio decode failed")
                case .prepareError:self.fail("Player preparation failed")
                case .rejected:self.fail("Player start rejected")
                }
            }
            if let pcm {output.play(pcm,done:done)}
            else if renderer==nil {output.system(head.text,done:done)}
            else {fail("Missing audio")}
        }
    }
    private func renderExpired(_ id:Int){
        guard renderID==id && rendering else{return}
        invalidateRender();deferred="Render timeout";pump()
    }
    private func playExpired(_ id:Int){
        if playID==id && active != nil {fail("Playback timeout")}
    }
    #if CHECKS
    func expireRender(){renderExpired(renderID)}
    func expirePlay(){playExpired(playID)}
    #endif
    func pause(){
        guard !paused && !stopped else{return}
        paused=true
        if let active {pending.insert(active,at:pending.startIndex)}
        invalidateRender();invalidatePlay()
    }
    func resume(){guard paused && !stopped else{return};paused=false;pump()}
    func stop(){
        guard !stopped else{return}
        stopped=true;pending=[];snapshot=[];invalidateRender();invalidatePlay()
    }
    private func fail(_ description:String){issue=description;stop();onFailure()}
}
