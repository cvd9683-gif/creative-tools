import AppKit
import Foundation

/// Only one Derby per hub port (Cathy, Dec 3: two copies were running). The first copy holds a lock file;
/// a second one asks it to show itself, then quits.
@MainActor
enum SingleCopy {
    private static var fd: Int32 = -1
    private static var showName: Notification.Name { .init("app.derby.mac.show.\(Hub.port)") }

    /// True if this copy is the only one. The lock goes away by itself when the process ends, even after a crash.
    static func claim() -> Bool {
        try? FileManager.default.createDirectory(at: Hub.dataDir, withIntermediateDirectories: true)
        fd = open(Hub.dataDir.appendingPathComponent("derby-app.lock").path, O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { return true }   // can't tell: run rather than refuse
        return flock(fd, LOCK_EX | LOCK_NB) == 0
    }

    static func askOtherToShow() {
        DistributedNotificationCenter.default().postNotificationName(showName, object: nil, userInfo: nil, deliverImmediately: true)
    }

    static func listen(_ show: @escaping @MainActor () -> Void) {
        DistributedNotificationCenter.default().addObserver(forName: showName, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { show() }
        }
    }
}
