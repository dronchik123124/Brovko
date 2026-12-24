import Foundation

/// Tells when a process is gone. A closed terminal takes its sessions along, and no hook reports that.
@MainActor
final class ProcessWatch {
    var ended: (Int32) -> Void = { _ in }

    private var watches: [Int32: any DispatchSourceProcess] = [:]

    func follow(_ processes: Set<Int32>) {
        for (process, watch) in watches where !processes.contains(process) {
            watch.cancel()
            watches[process] = nil
        }
        for process in processes where watches[process] == nil {
            let watch = DispatchSource.makeProcessSource(identifier: process, eventMask: .exit, queue: .main)
            watch.setEventHandler { [weak self] in
                MainActor.assumeIsolated { self?.end(process) }
            }
            watch.resume()
            watches[process] = watch
            // It may have ended before anybody looked, and nobody reports that
            if kill(process, 0) != 0, errno == ESRCH {
                DispatchQueue.main.async { [weak self] in
                    MainActor.assumeIsolated { self?.end(process) }
                }
            }
        }
    }

    private func end(_ process: Int32) {
        guard let watch = watches.removeValue(forKey: process) else { return }
        watch.cancel()
        ended(process)
    }
}
