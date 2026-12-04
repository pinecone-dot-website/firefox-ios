// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at http://mozilla.org/MPL/2.0/

import Foundation
import GeckoView
import WebEngine

// Entry points Fennec calls by symbol name, so Client never imports the GeckoEngine or
// GeckoView modules. The matching declarations are in Client/Gecko/GeckoBridge.swift.

@_silgen_name("fxios_gecko_run")
public func fxiosGeckoRun(
    _ argc: Int32,
    _ argv: UnsafeMutablePointer<UnsafeMutablePointer<Int8>?>,
    _ appDelegateClassName: String
) {
    // Device builds ship without the BrowserEngineKit process extensions (a dev certificate
    // can't get their entitlements), so Gecko runs everything in this process.
    let extensions = Bundle.main.bundleURL.appendingPathComponent("Extensions")
    if !FileManager.default.fileExists(atPath: extensions.path) {
        setenv("MOZ_FORCE_DISABLE_E10S", "1", 1)
    }
    // Gecko saves downloads here; it's the folder Fennec's Downloads panel lists.
    if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
        let downloads = documents.appendingPathComponent("Downloads")
        try? FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
        setenv("DOWNLOADS_DIRECTORY", downloads.path, 1)
    }
    GeckoEmbedder.setAppDelegateClassName(appDelegateClassName)
    GeckoRuntime.main(argc: argc, argv: argv)
}

@_silgen_name("fxios_gecko_make_engine")
public func fxiosGeckoMakeEngine() -> AnyObject {
    MainActor.assumeIsolated { GeckoEngine() }
}

@_silgen_name("fxios_gecko_make_session")
public func fxiosGeckoMakeSession() -> AnyObject {
    MainActor.assumeIsolated { GeckoEngineSession() }
}

@_silgen_name("fxios_gecko_will_terminate")
public func fxiosGeckoWillTerminate() {
    GeckoEmbedder.applicationWillTerminate()
}

@_silgen_name("fxios_gecko_memory_warning")
public func fxiosGeckoMemoryWarning() {
    GeckoEmbedder.applicationDidReceiveMemoryWarning()
}
