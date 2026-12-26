import Foundation
import CoreServices

// Only the serial worker queue calls this adapter. Do not log or retain definitions.
enum Lexicon {
    // Accept only transparent inflections of a dictionary-confirmed headword.
    static func suffix(_ word:String,_ head:String)->String? {
        if word==head {return ""}
        guard head.count>=2 else{return nil}
        for s in ["s","es","ing","ed","ly","ness"] {
            if word==head+s {return s}
            if head.hasSuffix("e"), ["ing","ed"].contains(s), word==head.dropLast()+s {return s}
            if let c=head.last, !"aeiou".contains(c), ["ing","ed"].contains(s),
               word==head+String(c)+s {return s}
        }
        if head.hasSuffix("y") {
            if word==head.dropLast()+"ies" {return "s"}
            if word==head.dropLast()+"ied" {return "ed"}
        }
        return nil
    }
    static let role=try! NSRegularExpression(pattern:#"(noun|verb)(?: \[[^\]]{1,45}\])?\s*\|\s*([^|]{1,90})\s*\|"#)
    static func first(_ field:String)->String {
        let item=field.components(separatedBy:",")[0].trimmingCharacters(in:.whitespaces)
        guard !item.isEmpty,item.count<=60,!item.contains(where:{$0.isWhitespace}) else{return ""}
        return item
    }
    static func parse(_ token:String,_ raw:String)->[String]? {
        let fields=raw.prefix(230).split(separator:"|",maxSplits:2)
        guard fields.count==3,fields[0].count<100,
              let name=fields[0].split(whereSeparator:{$0.isWhitespace}).first else{return nil}
        let head=name.lowercased().replacingOccurrences(of:"’",with:"'")
        guard head.allSatisfy({($0.isASCII && $0.isLetter) || $0=="'"}),
              let ending=suffix(token,head) else{return nil}
        // An entry may begin with a parenthesized conjugation. Never
        // substitute the pronunciation of that conjugation for its head.
        var guide=fields[0].contains("(") ? "" : first(String(fields[1]))
        var verb="",noun=""
        if ending.isEmpty && token.count>=3 && !token.contains("'") {
            let body=String(raw.prefix(18000))
            let limit=[" DERIVATIVES "," ORIGIN "," PHRASES "," PHRASAL VERBS "].compactMap{body.range(of:$0)?.lowerBound}.min() ?? body.endIndex
            let main=String(body[..<limit])
            for m in role.matches(in:main,range:NSRange(main.startIndex...,in:main)) {
                guard let r=Range(m.range(at:1),in:main),let g=Range(m.range(at:2),in:main) else {continue}
                let before=main[..<r.lowerBound]
                if before.hasSuffix("ad") || before.hasSuffix("pro") {continue}
                let variant=first(String(main[g]))
                if main[r]=="noun" && noun.isEmpty {noun=variant}
                if main[r]=="verb" && verb.isEmpty {verb=variant}
            }
        }
        if guide.isEmpty {guide = verb.isEmpty ? noun : verb}
        guard !guide.isEmpty else{return nil}
        return [head,guide,verb,noun,ending]
    }
    static func lookup(_ token:String)->[String]? {
        guard let d=DCSCopyTextDefinition(nil,token as CFString,CFRange(location:0,length:token.utf16.count))?.takeRetainedValue() else{return nil}
        return parse(token,d as String)
    }
    static let compatible=lookup("green")?[1]=="ɡrēn" && lookup("test")?[1]=="test" && lookup("nation")?[1]=="ˈnāSHən"
    static func hints(_ text:String)->[String:[String]] {
        guard compatible else{return [:]}
        var result=[String:[String]]()
        var seen=Set<String>()
        let tokens=text.replacingOccurrences(of:"’",with:"'").split(whereSeparator:{!($0.isASCII && $0.isLetter) && $0 != "'"})
        for s in tokens.prefix(32) where (3...36).contains(s.count) && (s.count>5 || s != s.uppercased()) {
            let key=s.lowercased()
            guard seen.insert(key).inserted else{continue}
            if let info=lookup(key) {result[key]=info}
            if key.hasSuffix("'s"),key.count>3 {
                let root=String(key.dropLast(2))
                if result[root]==nil {result[root]=lookup(root)}
            }
        }
        return result
    }
}
