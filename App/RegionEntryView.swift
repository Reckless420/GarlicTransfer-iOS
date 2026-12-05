import SwiftUI
import SafariServices

/// Prefer GarlicSaves' maintained browser workflow. It accepts encrypted
/// source and destination samples; the server performs its own conversion.
/// The experimental native approach remains explicitly opt-in.
@MainActor struct RegionEntryView:View {
    @ObservedObject var model:Model
    let onQueued:()->Void
    @Environment(\.dismiss) private var dismiss
    @State private var browser=false
    @State private var advanced=false

    var body:some View {
        NavigationStack {
            List {
                Section {
                    Button {browser=true} label:{
                        Label("Open GarlicSaves ReRegion",systemImage:"globe")
                            .font(.headline)
                    }
                    Text("Choose your account, the original encrypted save and a sample save from the destination region. GarlicSaves handles the conversion. No manual keystone extraction is needed.").font(.subheadline).foregroundStyle(.secondary)
                    Text("Sign in to GarlicSaves in the browser if prompted. Download the finished save when the job completes.").font(.caption).foregroundStyle(.secondary)
                } header:{Text("Recommended")}
                Section {
                    Button {advanced=true} label:{
                        Label("Advanced native ReRegion",systemImage:"flask")
                    }
                    Text("Use decrypted saves and a destination keystone with the experimental local preparation workflow.").font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle("ReRegion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction){Button("Close"){dismiss()}}}
            .sheet(isPresented:$browser){RegionOfficialBrowser().ignoresSafeArea()}
            .sheet(isPresented:$advanced){RegionView(model:model,onQueued:{advanced=false;onQueued()})}
        }
    }
}

private struct RegionOfficialBrowser:UIViewControllerRepresentable {
    func makeUIViewController(context:Context)->SFSafariViewController {
        let controller=SFSafariViewController(url:URL(string:"https://garlicsaves.com/reregion")!)
        controller.dismissButtonStyle = .done
        return controller
    }
    func updateUIViewController(_ uiViewController:SFSafariViewController,context:Context){}
}
