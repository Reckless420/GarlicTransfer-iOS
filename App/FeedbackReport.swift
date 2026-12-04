import Foundation
import UIKit
import Darwin

@MainActor enum FeedbackReport {
    private static var hardwareModel: String {
        #if targetEnvironment(simulator)
        return "Simulator (\(ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] ?? UIDevice.current.model))"
        #else
        var info = utsname()
        guard uname(&info) == 0 else { return UIDevice.current.model }
        let identifier = withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        return identifier.isEmpty ? UIDevice.current.model : "\(UIDevice.current.model) (\(identifier))"
        #endif
    }

    static func issueURL(bug: Bool, backend: String, processingMode: String, proxyEnabled: Bool, backgroundWork: Bool) -> URL? {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
        let body: String
        if bug {
            body = """
            ### Device Information
            - Device: \(hardwareModel)
            - iOS Version: \(UIDevice.current.systemVersion)
            - App Version: \(version)
            - Build: \(build)

            ### App Configuration
            - Oracle Backend: \(backend)
            - Processing Mode: \(processingMode)
            - Network Proxy Enabled: \(proxyEnabled ? "Yes" : "No")
            - Background Work: \(backgroundWork ? "Enabled" : "Disabled")

            ### Issue Description
            <!-- Describe your issue here -->

            ### Steps to Reproduce
            1.
            2.
            3.

            ### Expected Behavior

            ### Actual Behavior

            ### Additional Information
            <!-- Optional screenshots or redacted logs. Do not include account IDs, IP addresses, keys or save files. -->
            """
        } else {
            body = """
            ### Feedback or Feature Request
            <!-- Describe your suggestion or feedback -->

            ### Why would this be useful?

            ### Additional Information
            <!-- Do not include private account or save data. -->
            """
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "github.com"
        components.path = "/jxz4y/GarlicTransfer-iOS/issues/new"
        components.queryItems = [
            URLQueryItem(name: "template", value: bug ? "bug_report.md" : "feedback.md"),
            URLQueryItem(name: "title", value: bug ? "[Bug] " : "[Feedback] "),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }
}
