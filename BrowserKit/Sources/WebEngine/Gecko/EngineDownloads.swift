// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation

/// A download an engine saves to disk itself.
public struct EngineDownload: Equatable, Sendable {
    public enum State: Equatable, Sendable {
        case downloading
        case finished
        case canceled
        case failed(String?)
    }

    public let id: Int
    public let sourceURL: URL?
    /// Where the file is (being) saved.
    public let fileURL: URL
    public let mimeType: String?
    /// The expected size in bytes, if known.
    public let totalBytes: Int64?
    public let bytesDownloaded: Int64
    public let state: State
    public let isPrivate: Bool

    public init(id: Int,
                sourceURL: URL?,
                fileURL: URL,
                mimeType: String?,
                totalBytes: Int64?,
                bytesDownloaded: Int64,
                state: State,
                isPrivate: Bool) {
        self.id = id
        self.sourceURL = sourceURL
        self.fileURL = fileURL
        self.mimeType = mimeType
        self.totalBytes = totalBytes
        self.bytesDownloaded = bytesDownloaded
        self.state = state
        self.isPrivate = isPrivate
    }
}

@MainActor
public protocol EngineDownloadDelegate: AnyObject {
    func onDownloadStarted(_ download: EngineDownload)
    func onDownloadUpdated(_ download: EngineDownload)
}

/// An engine whose downloads are saved by the engine, not handed to the app as responses.
@MainActor
public protocol EngineDownloads: AnyObject {
    var downloadDelegate: EngineDownloadDelegate? { get set }
    func cancelDownload(id: Int)
}
