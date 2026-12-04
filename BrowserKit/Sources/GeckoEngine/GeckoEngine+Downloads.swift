// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import GeckoView
import WebEngine

extension GeckoEngine: EngineDownloads {
    public var downloadDelegate: EngineDownloadDelegate? {
        get { downloadForwarder.delegate }
        set {
            downloadForwarder.delegate = newValue
            GeckoRuntime.downloadDelegate = newValue == nil ? nil : downloadForwarder
        }
    }

    public func cancelDownload(id: Int) {
        GeckoRuntime.cancelDownload(id: id)
    }

    static func engineDownload(_ download: GeckoDownload) -> EngineDownload {
        let state: EngineDownload.State
        if !download.stopped {
            state = .downloading
        } else if download.succeeded {
            state = .finished
        } else if download.canceled {
            state = .canceled
        } else {
            state = .failed(download.error)
        }
        return EngineDownload(id: download.id,
                              sourceURL: URL(string: download.url),
                              fileURL: URL(fileURLWithPath: download.path),
                              mimeType: download.contentType,
                              totalBytes: download.totalBytes >= 0 ? download.totalBytes : nil,
                              bytesDownloaded: download.currentBytes,
                              state: state,
                              isPrivate: download.isPrivate)
    }
}

/// Passes `GeckoRuntime`'s download callbacks on as `EngineDownload`s.
final class GeckoDownloadForwarder: GeckoDownloadDelegate {
    weak var delegate: EngineDownloadDelegate?

    func onDownloadAdded(_ download: GeckoDownload) {
        delegate?.onDownloadStarted(GeckoEngine.engineDownload(download))
    }

    func onDownloadChanged(_ download: GeckoDownload) {
        delegate?.onDownloadUpdated(GeckoEngine.engineDownload(download))
    }
}
