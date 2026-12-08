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
    @State private var pendingCheck: IconRequest?
    @State private var verificationTask: Task<Void, Never>?

    private struct IconRequest {
        let id = UUID()
        let name: String?
    }

    private enum Failure {
        case unsupported, system(String)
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
                } else if pendingCheck != nil {
                    Text("iOS accepted the icon change. Check the Home Screen to verify it.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } footer: {
                if !supported {
                    Text("Icon switching is unavailable for this installation.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("App Icon")
        .onAppear { refresh(); scheduleVerification() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                refresh()
                scheduleVerification()
            } else {
                verificationTask?.cancel()
            }
        }
        .onDisappear { verificationTask?.cancel() }
        .alert("Unable to change app icon", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            switch failure {
            case .unsupported:
                Text("Icon switching is unavailable for this installation.")
            case .system(let detail):
                Text(detail)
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
        if let request = pendingCheck, installedName == request.name {
            pendingCheck = nil
        }
    }

    // The native completion handler reports success or failure. The icon
    // property may still be stale while SpringBoard presents its system UI.
    // Re-read it on activation and briefly while active, without inventing
    // a failure or claiming an unconfirmed icon is installed.
    private func scheduleVerification() {
        verificationTask?.cancel()
        guard let request = pendingCheck, scenePhase == .active else { return }
        verificationTask = Task { @MainActor in
            for _ in 0..<12 {
                do { try await Task.sleep(nanoseconds: 250_000_000) }
                catch { return }
                guard !Task.isCancelled, pendingCheck?.id == request.id else { return }
                refresh()
            }
        }
    }

    private func change(to name: String?) {
        guard !changing else { return }
        refresh()
        guard supported else {
            failure = .unsupported
            showError = true
            return
        }
        guard name != installedName || pendingCheck != nil else { return }
        verificationTask?.cancel()
        pendingCheck = nil
        changing = true
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                changing = false
                if let error = error as NSError? {
                    failure = .system("\(error.localizedDescription) (\(error.domain): \(error.code))")
                    showError = true
                    refresh()
                } else {
                    pendingCheck = IconRequest(name: name)
                    refresh()
                    scheduleVerification()
                }
            }
        }
    }
}
