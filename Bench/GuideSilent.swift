import Foundation
import CryptoKit

@MainActor final class Sink: Output,HeartRenderer {
    let heart=HeartInstallation.make() as! LocalHeart
    var renderIssue:RenderIssue {heart.renderIssue}
    var requests=[String](),buffers=[[Float]]()
    func system(_ text:String,done:@escaping @MainActor(End)->Void){fatalError()}
    func stop(){}
    func cancel(){heart.cancel()}
    func play(_ samples:[Float],done:@escaping @MainActor(End)->Void){
        precondition(samples.count>0 && samples.allSatisfy{$0.isFinite && abs($0)<=1} && samples.contains{abs($0)>0.001})
        buffers.append(samples)
        done(.drained)
    }
    func render(_ text:String,voice:String,completion:@escaping @MainActor([Float]?)->Void){
        precondition(voice=="af_heart")
        requests.append(text)
        heart.render(text,voice:voice,completion:completion)
    }
    func run(_ name:String,_ text:String,direct:Bool=false,grow:Bool=false) async -> [Float] {
        requests=[];buffers=[]
        var reader=PhraseReader()
        let p=Playback(output:self,heart:self)
        let started=Date()
        if direct {p.enqueue(text)}
        else {
            if grow {
                let words=text.split(separator:" ")
                for i in words.indices {
                    let partial=words.prefix(i+1).joined(separator:" ")
                    for _ in 0..<2 {p.observe(partial,reader:&reader)}
                }
            }
            for _ in 0..<12 {p.observe(text,reader:&reader)}
        }
        while !p.idle && !p.stopped && Date().timeIntervalSince(started)<30 {try? await Task.sleep(nanoseconds:5_000_000)}
        precondition(!p.stopped && p.idle && requests.joined(separator:" ")==text && buffers.count==requests.count)
        let samples=buffers.flatMap{$0}
        let digest=samples.withUnsafeBytes{SHA256.hash(data:$0).description.suffix(12)}
        let rms=sqrt(samples.reduce(0.0){$0+Double($1)*Double($1)}/Double(samples.count))
        print(name,requests.map{$0.split(separator:" ").count},buffers.map{$0.count},Int(Double(samples.count)/24),Int(Date().timeIntervalSince(started)*1000),String(format:"%.2f",20*log10(rms)),digest)
        fflush(stdout)
        return samples
    }
}
@main struct Suite {
    @MainActor static func main() async {
        let sink=Sink()
        var n=0
        while let row=readLine(){
            let cols=row.split(separator:"|")
            precondition(cols.count==4)
            n+=1
            _=await sink.run(String(n),String(cols[3]))
        }
        precondition(n==104)
        sink.cancel()
    }
}
