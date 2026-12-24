import AppKit
import CoreServices

/// What can go wrong between the app and a player that is asked something.
enum ScriptingError: Error, Equatable {
    case notRunning
    /// The person has not decided yet, and an ordinary event may not bring up the question.
    case needsPermission
    case denied
    case timedOut
    /// There is no such track or value right now.
    case unavailable(Int)

    init(status: Int) {
        self = switch status {
        case Int(procNotFound), Int(connectionInvalid): .notRunning
        case Int(errAEEventWouldRequireUserConsent): .needsPermission
        case Int(errAEEventNotPermitted), Int(errAETargetAddressNotPermitted): .denied
        case Int(errAETimeout): .timedOut
        default: .unavailable(status)
        }
    }
}

/// The number behind a four letter word of a scripting dictionary, such as "pTrk".
func fourCC(_ word: StaticString) -> FourCharCode {
    precondition(word.utf8CodeUnitCount == 4)
    return word.withUTF8Buffer { $0.reduce(0) { $0 << 8 | FourCharCode($1) } }
}

/// Says which value of another app is meant: "name of current track", "URL of tab 3 of window 1".
enum Specifier {
    static func property(_ code: StaticString, of container: NSAppleEventDescriptor = .null()) -> NSAppleEventDescriptor {
        make(want: fourCC("prop"), form: fourCC("prop"), key: NSAppleEventDescriptor(typeCode: fourCC(code)), of: container)
    }

    /// The index starts with 1.
    static func element(_ kind: StaticString, _ index: Int, of container: NSAppleEventDescriptor = .null()) -> NSAppleEventDescriptor {
        make(want: fourCC(kind), form: fourCC("indx"), key: NSAppleEventDescriptor(int32: Int32(index)), of: container)
    }

    static func every(_ kind: StaticString, of container: NSAppleEventDescriptor = .null()) -> NSAppleEventDescriptor {
        var all = fourCC("all ")
        let ordinal = NSAppleEventDescriptor(descriptorType: fourCC("abso"), bytes: &all, length: MemoryLayout.size(ofValue: all))
        return make(want: fourCC(kind), form: fourCC("indx"), key: ordinal ?? .null(), of: container)
    }

    private static func make(
        want: FourCharCode, form: FourCharCode, key: NSAppleEventDescriptor, of container: NSAppleEventDescriptor
    ) -> NSAppleEventDescriptor {
        let record = NSAppleEventDescriptor.record()
        record.setDescriptor(NSAppleEventDescriptor(typeCode: want), forKeyword: fourCC("want"))
        record.setDescriptor(NSAppleEventDescriptor(enumCode: form), forKeyword: fourCC("form"))
        record.setDescriptor(key, forKeyword: fourCC("seld"))
        record.setDescriptor(container, forKeyword: fourCC("from"))
        return record.coerce(toDescriptorType: fourCC("obj ")) ?? record
    }
}

/// A running app that answers Apple events. Every call blocks until the answer comes, so none belongs on the main thread.
///
/// Plain events and not the text of a script: the values come with their types, so no comma in a title
/// and no number format of another language can break them.
struct ScriptTarget {
    private static let patience = 2.0

    private let pid: pid_t

    /// The process and not the bundle identifier is the address: this way an event never starts a closed app,
    /// and macOS 27 waits forever when it is asked about a closed Spotify by its identifier.
    init(app: String) throws(ScriptingError) {
        guard let running = NSRunningApplication.running(app) else { throw .notRunning }
        pid = running.processIdentifier
    }

    var address: NSAppleEventDescriptor { NSAppleEventDescriptor(processIdentifier: pid) }

    func get(_ specifier: NSAppleEventDescriptor) throws(ScriptingError) -> NSAppleEventDescriptor {
        let answer = try send("core", "getd", direct: specifier)
        // "missing value" is an answer and not an error
        guard let answer, answer.typeCodeValue != fourCC("msng") else { throw .unavailable(Int(errAENoSuchObject)) }
        return answer
    }

    func set(_ specifier: NSAppleEventDescriptor, to value: NSAppleEventDescriptor) throws(ScriptingError) {
        try send("core", "setd", direct: specifier, data: value)
    }

    @discardableResult
    func send(
        _ suite: StaticString, _ name: StaticString, direct: NSAppleEventDescriptor? = nil, data: NSAppleEventDescriptor? = nil
    ) throws(ScriptingError) -> NSAppleEventDescriptor? {
        let event = NSAppleEventDescriptor(
            eventClass: fourCC(suite), eventID: fourCC(name), targetDescriptor: address,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID)
        )
        if let direct { event.setParam(direct, forKeyword: fourCC("----")) }
        if let data { event.setParam(data, forKeyword: fourCC("data")) }

        let reply: NSAppleEventDescriptor
        do {
            // Without the last option any event could bring up the question about the permission, at any moment
            reply = try event.sendEvent(
                options: [.waitForReply, .neverInteract, .init(rawValue: UInt(kAEDoNotPromptForUserConsent))], timeout: Self.patience
            )
        } catch {
            throw ScriptingError(status: (error as NSError).code)
        }
        // An error of the app itself comes inside the reply and is not thrown
        if let status = reply.paramDescriptor(forKeyword: fourCC("errn"))?.int32Value, status != 0 {
            throw ScriptingError(status: Int(status))
        }
        return reply.paramDescriptor(forKeyword: fourCC("----"))
    }
}

extension NSAppleEventDescriptor {
    var items: [NSAppleEventDescriptor] { numberOfItems > 0 ? (1...numberOfItems).compactMap(atIndex) : [] }
}

extension NSRunningApplication {
    static func running(_ app: String) -> NSRunningApplication? {
        runningApplications(withBundleIdentifier: app).first { !$0.isTerminated }
    }
}
