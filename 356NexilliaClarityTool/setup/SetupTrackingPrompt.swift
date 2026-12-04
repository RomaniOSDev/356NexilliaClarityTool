//
//  SetupTrackingPrompt.swift
//

import AppTrackingTransparency
import UIKit

/// Requests App Tracking Transparency. Safe to call from any launch path.
@MainActor
final class SetupTrackingPrompt {
    static let shared = SetupTrackingPrompt()

    private var inFlight: Task<Void, Never>?

    func requestIfNeeded() async {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        let request = inFlight ?? Task { await Self.present() }
        inFlight = request
        await request.value
        inFlight = nil
    }

    private static func present() async {
        var attempts = 0
        while UIApplication.shared.applicationState != .active {
            guard attempts < 50 else { return }
            attempts += 1
            try? await Task.sleep(for: .milliseconds(100))
        }
        try? await Task.sleep(for: .seconds(1))
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        _ = await ATTrackingManager.requestTrackingAuthorization()
    }
}
