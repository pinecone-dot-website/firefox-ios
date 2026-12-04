// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

#if GECKO_ENGINE
import Common
import WebEngine

/// Puts the downloads Gecko saves into Fennec's download queue, for the window that last showed
/// a Gecko tab, so they get Fennec's progress and "Download completed" toasts.
@MainActor
final class GeckoDownloads: EngineDownloadDelegate {
    static let shared = GeckoDownloads()

    /// The window new downloads belong to.
    var windowUUID: WindowUUID?
    private var active: [Int: EngineSavedDownload] = [:]
    private let queue: DownloadQueue

    init(queue: DownloadQueue = AppContainer.shared.resolve()) {
        self.queue = queue
    }

    /// Starts listening to `engine`'s downloads. Safe to call more than once.
    func attach(to engine: Engine) {
        guard let downloads = engine as? EngineDownloads, downloads.downloadDelegate !== self else { return }
        downloads.downloadDelegate = self
    }

    func onDownloadStarted(_ download: EngineDownload) {
        guard let windowUUID, active[download.id] == nil else { return }
        let engine = GeckoBridge.engine as? EngineDownloads
        let saved = EngineSavedDownload(originWindow: windowUUID, download: download) { id in
            Task { @MainActor in engine?.cancelDownload(id: id) }
        }
        active[download.id] = saved
        queue.enqueue(saved)
        saved.update(download)
    }

    func onDownloadUpdated(_ download: EngineDownload) {
        guard let saved = active[download.id] else { return }
        saved.update(download)
        if download.state != .downloading {
            active[download.id] = nil
        }
    }
}
#endif
