import Foundation
import Segmentify

/// The account both demo apps (iOS and Android) run against: the Segmentify
/// Playground web shop, Vela Market. Its catalog is the demo's catalog.
/// These are production endpoints of an account that exists for playground use.
///
/// The Firebase project (`GoogleService-Info.plist`) is `segmentify-playground`,
/// the one this account's push settings name. The bundle id is still the one
/// of `Demo/native-push-app`. Firebase has no APNs key for it yet, so no
/// notification reaches the app.
enum SegmentifyPushConfiguration {
    static var apiKey: String { DemoEnvironment.apiKey }
    static var dataCenterUrl: String { DemoEnvironment.dataCenterUrl }
    static var pushDataCenterUrl: String { DemoEnvironment.pushDataCenterUrl }
    static var subDomain: String { DemoEnvironment.subDomain }
    static let permissionInfoUserId = "2"

    static func apply() {
        DemoEnvironment.apply()
    }
}

/// Backend settings for this demo. The defaults are the playground account above. To run against another
/// environment (e.g. Unifonic), override any value without editing code, either as an
/// environment variable in the scheme (Edit Scheme > Run > Arguments) or in a gitignored
/// Secrets.plist in the app target. See Demo/README.md and Demo/Secrets.example.plist.
enum DemoEnvironment {
    static var apiKey: String { value("SEGMENTIFY_API_KEY") ?? "6ad184bc-1561-432c-9422-fc862a8ee59a" }
    static var dataCenterUrl: String { value("SEGMENTIFY_DATA_CENTER_URL") ?? "https://per2.segmentify.com" }
    static var pushDataCenterUrl: String { value("SEGMENTIFY_PUSH_DATA_CENTER_URL") ?? "https://psh2.segmentify.com" }
    static var subDomain: String { value("SEGMENTIFY_SUB_DOMAIN") ?? "playground.segmentify.com" }

    static func apply() {
        SegmentifyManager.setConfig(
            apiKey: apiKey,
            dataCenterUrl: dataCenterUrl,
            subDomain: subDomain
        )
        SegmentifyManager.setPushConfig(dataCenterUrlPush: pushDataCenterUrl)
    }

    private static let secrets: [String: Any] = {
        guard let url = Bundle.main.url(forResource: "Secrets", withExtension: "plist"),
              let values = NSDictionary(contentsOf: url) as? [String: Any] else {
            return [:]
        }
        return values
    }()

    private static func value(_ key: String) -> String? {
        let raw = ProcessInfo.processInfo.environment[key] ?? secrets[key] as? String
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
