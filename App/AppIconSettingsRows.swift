import SwiftUI
import UIKit

/// The installed icon is the source of truth, not a saved preference.
@MainActor
struct AppIconSettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var installedName: String?
    @State private var changing = false
    @State private var supported = false
    @State private var showError = false
    @State private var failure: Failure = .unsupported

    private enum Failure {
        case unsupported, system(String), notConfirmed
    }

    var body: some View {
        List {
            Section {
                iconRow("Angel Garlic", preview: "AngelIconPreview", name: nil, isDefault: true)
                iconRow("Classic Garlic", preview: "ClassicIconPreview", name: "ClassicIcon")
                if changing {
                    HStack {
                        ProgressView()
                        Text("Changing app icon…")
                    }.foregroundStyle(.secondary)
                }
            } footer: {
                if !supported {
                    Text("Icon switching is unavailable for this installation.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("App Icon")
        .onAppear { refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .alert("Unable to change app icon", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            switch failure {
            case .unsupported:
                Text("Icon switching is unavailable for this installation.")
            case .system(let detail):
                Text(detail)
            case .notConfirmed:
                Text("The system did not confirm the requested icon.")
            }
        }
    }

    private func iconRow(_ title: LocalizedStringKey, preview: String, name: String?, isDefault: Bool = false) -> some View {
        let selected = installedName == name
        return Button {
            change(to: name)
        } label: {
            HStack(spacing: 12) {
                Image(preview)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 11))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).foregroundStyle(.primary)
                    if isDefault {
                        Text("Default icon").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if selected {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // Even unsupported installations must respond with an explanation.
        .disabled(changing)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func refresh() {
        let app = UIApplication.shared
        installedName = app.alternateIconName
        supported = app.supportsAlternateIcons
    }

    private func change(to name: String?) {
        guard !changing else { return }
        refresh()
        guard supported else {
            failure = .unsupported
            showError = true
            return
        }
        guard name != installedName else { return }
        changing = true
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                changing = false
                refresh()
                if let error = error as NSError? {
                    failure = .system("\(error.localizedDescription) (\(error.domain): \(error.code))")
                    showError = true
                } else if installedName != name {
                    failure = .notConfirmed
                    showError = true
                }
            }
        }
    }
}
