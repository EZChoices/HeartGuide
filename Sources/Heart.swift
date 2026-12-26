import Foundation
import Darwin

@MainActor enum HeartInstallation {
    static func make() -> HeartRenderer? {
        #if FIXTURE
        return nil
        #else
        guard let base = Bundle.main.resourceURL else { return nil }
        return LocalHeart(root: base.appendingPathComponent("Heart"))
        #endif
    }
}

// One serialized pipe exchange per phrase. Only the worker queue touches the
// file handles. Cancellation can terminate the child even during a blocking read.
private final class Worker: @unchecked Sendable {
    let process = Process()
    private let lock = NSLock()
    private var cancelled = false
    private var writer: FileHandle?
    private var reader: FileHandle?
    init(_ exe: URL) {
        process.executableURL = exe
        process.currentDirectoryURL = exe.deletingLastPathComponent()
        process.environment = ["PATH":"/usr/bin:/bin","LANG":"en_US.UTF-8",
            "TMPDIR": NSTemporaryDirectory(), "OPENBLAS_NUM_THREADS":"1",
            "JOBLIB_MULTIPROCESSING":"0"]
        process.standardError = FileHandle.nullDevice
    }
    func close() {
        lock.lock()
        cancelled = true
        let running = process.isRunning
        lock.unlock()
        if running { process.terminate() }
    }
    private func connect() throws {
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        writer = input.fileHandleForWriting
        reader = output.fileHandleForReading
        _ = fcntl(writer!.fileDescriptor, F_SETNOSIGPIPE, 1)
        lock.lock()
        defer { lock.unlock() }
        guard !cancelled else { throw Failure.closed }
        try process.run()
    }
    enum Failure: Error { case closed, render(RenderIssue) }
    func exchange(_ request: Data, _ ticket: UInt32) throws -> ([Float], UInt64) {
        if writer == nil { try connect() }
        guard let writer, let reader, process.isRunning else { throw Failure.closed }
        try writer.write(contentsOf: request)
        func read(_ count: Int) throws -> Data {
            var data = Data()
            while data.count < count {
                guard let part = try reader.read(upToCount: count-data.count), !part.isEmpty
                else { throw Failure.closed }
                data.append(part)
            }
            return data
        }
        let header = try read(16)
        let id = header.withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) }
        let size = header.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 4, as: UInt32.self) }
        let elapsed = header.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 8, as: UInt64.self) }
        if id == ticket && size == 0 { throw Failure.render(RenderIssue(rawValue:elapsed) ?? .unavailable) }
        guard id == ticket, size > 0, size <= 480000*4, size % 4 == 0 else { throw Failure.closed }
        let bytes = try read(Int(size))
        var pcm = [Float](repeating: 0, count: Int(size)/4)
        _ = pcm.withUnsafeMutableBytes { bytes.copyBytes(to: $0) }
        return (pcm,elapsed)
    }
}

@MainActor final class LocalHeart: HeartRenderer {
    private let exe: URL
    private let queue = DispatchQueue(label:"Heart.worker",qos:.userInitiated)
    private var worker: Worker?
    private var ticket: UInt32 = 0
    private(set) var renderIssue: RenderIssue = .unavailable
    private(set) var synthesisNS: UInt64 = 0
    init?(root: URL) {
        exe = root.appendingPathComponent("bin/python3.11")
        guard FileManager.default.isExecutableFile(atPath: exe.path),
              ["worker.py","models.json","voices-v1.0.bin","kokoro-v1.0.onnx"].allSatisfy({
                  FileManager.default.isReadableFile(atPath: root.appendingPathComponent($0).path)
              }) else { return nil }
    }
    func cancel() {
        ticket &+= 1
        worker?.close()
        worker = nil
    }
    func render(_ text: String, voice: String, completion: @escaping @MainActor ([Float]?) -> Void) {
        renderIssue = .input
        guard voice == "af_heart", (1...512).contains(text.utf8.count) else { completion(nil); return }
        ticket &+= 1
        let id = ticket
        let child = worker ?? Worker(exe)
        worker = child
        queue.async {
            let result = Result {
                let body=try JSONSerialization.data(withJSONObject:["phrase":text,"hints":Lexicon.hints(text)])
                guard body.count<=16384 else {throw Worker.Failure.render(.length)}
                let request=[id,UInt32(body.count)].withUnsafeBytes{Data($0)} + body
                return try child.exchange(request,id)
            }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.ticket == id, self.worker === child else { return }
                switch result {
                case .success(let pair):
                    self.synthesisNS = pair.1
                    completion(pair.0)
                case .failure(let error):
                    if case Worker.Failure.render(let issue) = error { self.renderIssue = issue }
                    else { self.renderIssue = .unavailable }
                    self.cancel()
                    completion(nil)
                }
            }
        }
    }
    deinit { worker?.close() }
}
