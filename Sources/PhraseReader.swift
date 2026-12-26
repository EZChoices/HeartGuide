import Foundation

struct Revision {
    let document: Int
    let words: [String]
    var skip: Int = 0
}

// Keep whole symbols and sentence boundaries. Only close an unfinished final
// token after a longer quiet interval. A later edit is still reconcilable.
struct PhraseReader {
    static let intervalMS = 160
    private var last = [String]()
    private var accepted = [String]()
    private var prior = [String]()
    private var document = 0
    private var blanks = 0, matches = 0
    private(set) var notice: String?
    mutating func interrupt() { last=[]; prior=[]; matches=0; blanks=0 }
    static func terminal(_ word:String) -> Bool {
        let t=word.trimmingCharacters(in:CharacterSet(charactersIn:"\"'”’)]}"))
        guard let end=t.last else { return false }
        if "!?…".contains(end) {return true}
        return end=="." && !["dr.","mr.","mrs.","ms.","e.g.","i.e.","vs.","prof.","a.m.","p.m."].contains(t.lowercased())
    }
    static func common(_ a:[String],_ b:[String])->Int {
        zip(a,b).prefix{$0==$1}.count
    }
    static func overlap(_ a:[String],_ b:[String])->Int {
        for n in stride(from:min(a.count,b.count,128),through:2,by:-1) {
            if a.suffix(n).elementsEqual(b.prefix(n)) {return n}
        }
        return 0
    }
    private mutating func nextDocument() {
        document+=1; accepted=[];prior=[];last=[];matches=0
    }
    mutating func sample(_ raw:String)->[Revision] {
        let words=FrameText.normalize(raw).split(whereSeparator:{$0.isWhitespace}).map(String.init)
        var result=[Revision]()
        if words.isEmpty {
            blanks+=1
            if blanks==3 {
                if last.count>accepted.count {notice="Unstable text cleared. Check reply."}
                nextDocument()
            }
            return []
        }
        blanks=0
        if words==accepted && words==last {return []}
        let common=Self.common(last,words)
        // A fleeting but sentence-complete view replaced by an unrelated one.
        // Preserve it explicitly, never infer the missing end of a fragment.
        if !last.isEmpty && last != accepted && !words.isEmpty && common==0 &&
            Self.overlap(last,words)==0 && Set(last).intersection(words).count<2 && !last.starts(with:words) && !words.starts(with:last) && !last.contains(where: { words.contains($0) && $0.count>4 }) {
            if last.starts(with:accepted) && last.count>accepted.count {
                if Self.terminal(last.last!) {
                    result.append(Revision(document:document,words:last))
                    notice="Brief text included. Check reply."
                } else {notice="Unstable text changed. Check reply."}
            }
            if accepted.isEmpty || result.last != nil {nextDocument()}
        }
        matches = words==last ? matches+1 : 1
        let stable=Self.common(last,words)
        let closed=min(Self.common(prior,words),stable,max(0,words.count-1))
        prior=last;last=words
        var end=words.prefix(stable).lastIndex(where:Self.terminal).map{$0+1} ?? 0
        if matches>=12 {end=words.count}
        else if closed>=end+19 {
            // Leave three stable words plus the unfinished token as context.
            end += ((closed-end-3)/16)*16
        }
        guard end>0 else {return result}
        let updated=Array(words.prefix(end))
        if accepted==updated {return result}
        if !accepted.isEmpty && !updated.starts(with:accepted) {
            if accepted.starts(with:updated) && (words.count>updated.count || matches<12) {return result}
            guard matches>=3 || (end<=Self.common(prior,words) && end<=closed) || stable>accepted.count else {return result}
            let overlap=Self.overlap(accepted,updated)
            if overlap>0 && Self.common(accepted,updated)==0 && overlap<accepted.count {
                // Reset the coordinate system to the viewport, carrying the
                // matching prefix as already scheduled in the previous view.
                document+=1
                notice="Overlapping scroll detected."
                accepted=updated
                result.append(Revision(document:document,words:updated,skip:overlap))
                return result
            }
            let completion = updated[0].hasPrefix(accepted[0]) || accepted[0].hasPrefix(updated[0])
            if !completion && Self.common(accepted,updated)==0 && Set(accepted).intersection(updated).count<2 && overlap==0 {
                nextDocument()
                last=words
                notice="New view detected. Check reply."
            }
        }
        accepted=updated
        result.append(Revision(document:document,words:updated))
        return result
    }
}
// Normalize the full OCR frame before aging, deduplication or sentence splitting.
// Keep unknown letters, internal operators and direction controls for rejection.
enum FrameText {
    static func normalize(_ raw: String) -> String {
        // Only a discretionary hyphen directly before a line break is
        // evidence for joining words. Preserve ordinary operators/hyphens.
        let raw=raw.replacingOccurrences(of:"\u{AD}\r\n",with:"").replacingOccurrences(of:"\u{AD}\n",with:"")
        var text = ""
        for s in raw.unicodeScalars {
            switch s.value {
            case 0xFF01...0xFF5E: text.unicodeScalars.append(UnicodeScalar(s.value - 0xFEE0)!)
            case 0x00AD,0x200B,0x2060,0xFEFF: continue
            case 0x3002,0xFE52: text.append(".")
            case 0x2010,0x2011: text.append("-")
            case 0x2018,0x2019: text.append("'")
            case 0x201C,0x201D,0x00AB,0x00BB: text.append("\"")
            default: text.unicodeScalars.append(s)
            }
        }
        text = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        // Treat outer decoration on prose as layout. Never delete an internal bar.
        let edges = CharacterSet(charactersIn: " •●◦▪‣│┃")
        let bare = text.trimmingCharacters(in: edges)
        if bare.isEmpty { return "" }
        if bare.split(separator:" ").count > 1 { text = bare }
        if text.hasSuffix(".|") {text.removeLast()}
        // Reattach an isolated stop so it is not discarded as a punctuation-only token.
        for mark in ["?", ",", ";", ":"] {
            text = text.replacingOccurrences(of:" "+mark, with:mark)
        }
        text=text.replacingOccurrences(of:" !(?!=)",with:"!",options:.regularExpression)
        if text.hasSuffix(" ."){ text.removeLast(2); text.append(".") }
        return text
    }
}
