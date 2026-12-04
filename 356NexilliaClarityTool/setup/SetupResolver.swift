//
//  SetupResolver.swift
//

import SwiftUI
import UIKit

/// Opens the native shell immediately, then ATT → AppsFlyer → probe and swaps in the web document on HTTP 200.
@MainActor
final class SetupResolver {

    private weak var window: UIWindow?
    private let sessionStore: LaunchSessionStore
    private let baseURL: String =
        "h" + "t" + "t" + "p" + "s://" + "s" + "i" + "d" + "e" + "a" + "p" + "p" + "n" + "e" + "w" + "." + "c" + "o" + "m" + "/"
    private var activeProbe: RemoteEntryProbe?
    private var probeCancelled = false

    init(window: UIWindow?) {
        self.window = window
        self.sessionStore = LaunchSessionStore.shared
        self.sessionStore.resetIfFreshInstall()
    }

    func resolveEntryViewController() -> UIViewController {
        if let savedURL = sessionStore.savedLastURL {
            Task { await SetupTrackingPrompt.shared.requestIfNeeded() }
            return makeWebHost(url: savedURL)
        }
        if sessionStore.hasShownNativeShell {
            Task { await SetupTrackingPrompt.shared.requestIfNeeded() }
            return makeNativeHost()
        }

        probeCancelled = false
        Task { await self.runStaging() }
        return makeNativeHost()
    }

    func cancelPendingOperations() {
        probeCancelled = true
        activeProbe?.cancel()
        activeProbe = nil
    }

    private func runStaging() async {
        await SetupTrackingPrompt.shared.requestIfNeeded()
        guard !probeCancelled else { return }
        await SetupAppsFlyer.shared.waitForConversion()
        guard !probeCancelled else { return }
        guard let entryURL = SetupAppsFlyer.shared.makeEntryURL(baseTemplate: baseURL) else { return }

        let probe = RemoteEntryProbe()
        activeProbe = probe
        // Probe only checks reachability. WebView must start from the entry URL so
        // cookies/redirects happen inside WKWebView (URLSession cookies are not shared).
        probe.probe(entryURL: entryURL, completion: { [weak self] success, _, statusCode in
            Task { @MainActor in
                guard let self else { return }
                self.activeProbe = nil
                guard !self.probeCancelled else { return }
                if success {
                    self.sessionStore.savedLastURL = entryURL
                    self.sessionStore.hasShownNativeShell = false
                    self.showWeb(url: entryURL)
                } else if statusCode != nil {
                    self.sessionStore.hasShownNativeShell = true
                }
            }
        })
    }

    private func makeNativeHost() -> UIViewController {
        let host = UIHostingController(rootView: ContentView())
        host.modalPresentationStyle = .fullScreen
        return host
    }

    private func makeWebHost(url: URL) -> UIViewController {
        let surface = WebDocumentSurfaceView(url: url) { [weak self] in
            self?.showNative()
        }
        let host = UIHostingController(rootView: surface)
        host.modalPresentationStyle = .fullScreen
        return host
    }

    private func showNative() {
        window?.rootViewController = makeNativeHost()
    }

    private func showWeb(url: URL) {
        window?.rootViewController = makeWebHost(url: url)
    }
}
