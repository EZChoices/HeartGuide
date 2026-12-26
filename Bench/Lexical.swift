import Foundation
@main struct Probe {
    static func main() throws {
        precondition(Lexicon.compatible)
        while let text=readLine() {
            let hints=Lexicon.hints(text)
            let data=try JSONEncoder().encode(hints)
            print(String(decoding:data,as:UTF8.self))
        }
    }
}
