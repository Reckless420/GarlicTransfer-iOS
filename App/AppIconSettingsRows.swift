import SwiftUI
import UIKit

/// The installed icon is the source of truth, not a saved preference.
@MainActor
struct AppIconSettingsRows: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var installedName: String?
    @State private var changing = false
    @State private var showError = false

    private var supported: Bool { UIApplication.shared.supportsAlternateIcons }

    var body: some View {
        Group {
            iconRow("Angel Garlic", preview: "AngelIconPreview", name: nil, isDefault: true)
            iconRow("Classic Garlic", preview: "ClassicIconPreview", name: "ClassicIcon")
            if !supported {
                Text("Icon switching is unavailable for this installation.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { refresh() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .alert("Unable to change app icon", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your current icon has not been changed. Try again from the installed app.")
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
        }
        .buttonStyle(.plain)
        .disabled(!supported || changing)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func refresh() {
        installedName = UIApplication.shared.alternateIconName
    }

    private func change(to name: String?) {
        guard supported, !changing, name != UIApplication.shared.alternateIconName else { return }
        changing = true
        UIApplication.shared.setAlternateIconName(name) { error in
            DispatchQueue.main.async {
                changing = false
                refresh()
                showError = error != nil
            }
        }
    }
}
