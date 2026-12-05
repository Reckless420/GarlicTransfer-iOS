import SwiftUI
import SafariServices

/// Open the official public dashboard in-app, retaining its live charts and
/// time-range selector. No app credentials, PSN details or GitHub tokens
/// are injected into the browser, and no undocumented API is assumed.
struct GarlicSavesStatsBrowser:UIViewControllerRepresentable {
    func makeUIViewController(context:Context)->SFSafariViewController {
        let url=URL(string:"https://garlicsaves.com/stats")!
        let config=SFSafariViewController.Configuration()
        config.entersReaderIfAvailable=false
        config.barCollapsingEnabled=true
        let controller=SFSafariViewController(url:url,configuration:config)
        controller.dismissButtonStyle = .done
        return controller
    }
    func updateUIViewController(_ uiViewController:SFSafariViewController,context:Context){}
}
