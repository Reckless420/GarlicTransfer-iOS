import SwiftUI
import GarlicCore

// Display-only aliases. Never modify the real account, console or file values.
@MainActor extension Model {
    func privacyAccountName(_ account:SavedPSNAccount,enabled:Bool)->String {
        guard enabled else{return account.name}
        return "Account \((psnAccounts.accounts.firstIndex(where:{$0.id==account.id}) ?? 0)+1)"
    }
    func privacyConsoleName(_ console:LocatedConsole,enabled:Bool)->String {
        guard enabled else{return console.info.name}
        return "Console \((located.firstIndex(where:{$0.id==console.id}) ?? 0)+1)"
    }
    func privacySaveName(_ item:Item,enabled:Bool)->String {
        guard enabled else{return item.filename}
        return "Save \((items.firstIndex(where:{$0.id==item.id}) ?? 0)+1)"
    }
    func privacyOriginalName(_ file:DownloadedFile,enabled:Bool)->String {
        guard enabled else{return file.name}
        return "Original \((downloadedFiles.firstIndex(where:{$0.id==file.id}) ?? 0)+1)"
    }
}

// SwiftUI secure entry prevents the original value from becoming a display label.
struct PrivacyTextField:View {
    @AppStorage("privacyMode") private var privacyMode=false
    let title:LocalizedStringKey
    @Binding var text:String
    init(_ title:LocalizedStringKey,text:Binding<String>) {
        self.title=title
        self._text=text
    }
    var body:some View {
        Group {
            if privacyMode {
                SecureField(title,text:$text).textContentType(nil)
            } else {
                TextField(title,text:$text)
            }
        }
    }
}

private struct PrivacySearchModifier:ViewModifier {
    @AppStorage("privacyMode") private var privacyMode=false
    @Binding var text:String
    let prompt:LocalizedStringKey
    func body(content:Content)->some View {
        if privacyMode {
            content.safeAreaInset(edge:.top,spacing:0) {
                SecureField(prompt,text:$text)
                    .textContentType(nil).textInputAutocapitalization(.never).autocorrectionDisabled()
                    .padding(10).background(.regularMaterial)
            }
        } else {
            content.searchable(text:$text,prompt:Text(prompt))
        }
    }
}

extension View {
    func privacySearchable(text:Binding<String>,prompt:LocalizedStringKey)->some View {
        modifier(PrivacySearchModifier(text:text,prompt:prompt))
    }
}
