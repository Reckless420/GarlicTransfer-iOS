import SwiftUI
import UIKit
import Darwin
import GarlicCore

@MainActor struct LocalJBWorkerSettingsView:View {
    @Environment(\.garlicScreenPalette) private var palette
    @AppStorage("privacyMode") private var privacyMode=false
    @ObservedObject var model:Model
    @AppStorage("maximumJBFirmware") private var limit=JBFirmware.defaultLimit
    @AppStorage("localJBWorkerIP") private var savedIP=""
    @AppStorage("localJBWorkerHostID") private var savedHostID=""
    @AppStorage("localJBWorkerFirmware") private var savedFirmware=""
    @AppStorage("localJBWorkerManual") private var savedManual=false
    @State private var manualFirmware=""
    @State private var checks:[LocalJBPortResult]=[]
    @State private var confirmDirect=false
    @State private var draft=""
    @State private var manualIP=""
    @State private var results:[LocatedConsole]=[]
    @State private var running=false
    @State private var message=""
    @AppStorage("localJBAutoDeploy") private var autoDeploy=true
    @AppStorage("localJBStopAfterWork") private var autoStop=false
    @AppStorage("localJBLoaderPort") private var loaderPort=9021
    private var blocked:Bool {running || !model.canSwitchBackend}
    var body:some View {
        List {
            Group {
            Section("Maximum JB firmware") {
                TextField("13.60",text:$draft).keyboardType(.decimalPad).disabled(blocked)
                Button("Save firmware limit") {
                    guard let value=JBFirmware.limit(draft) else{message="Enter a version such as 13.60.";return}
                    limit=value.description;draft=limit;message="Firmware limit saved."
                    if !JBFirmware.eligible(savedFirmware,limit:limit){clearSelection()}
                }.disabled(blocked || JBFirmware.limit(draft)==nil || draft==limit)
                Button("Restore default firmware limit"){limit=JBFirmware.defaultLimit;draft=limit;message="Default firmware limit restored.";if !JBFirmware.eligible(savedFirmware,limit:limit){clearSelection()}}.disabled(blocked)
                Text("This is a console eligibility filter, not a guarantee of jailbreak support.").font(.caption).foregroundStyle(.secondary)
            }
            Section("JB PS5") {
                if !savedIP.isEmpty {
                    LabeledContent("Selected console",value:(privacyMode ? model.localized("Hidden in Privacy mode") : savedIP))
                    LabeledContent("Firmware",value:(JBFirmware(savedFirmware)?.description ?? "Unknown")+(savedManual ? " (user supplied)" : ""))
                    LabeledContent("Connection",value:savedManual ? "Direct IP" : "Sony discovery")
                    Button("Clear selection",role:.destructive){clearSelection();message=""}.disabled(blocked)
                }
                PrivacyTextField("PS5 IPv4 address (optional)",text:$manualIP).keyboardType(.numbersAndPunctuation).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(blocked)
                Button("Locate JB PS5"){scan()}.disabled(blocked)
                TextField("PS5 firmware (e.g. 5.50)",text:$manualFirmware).keyboardType(.decimalPad).disabled(blocked)
                Button("Connect directly by IP"){confirmDirect=true}.disabled(blocked || manualIP.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || !JBFirmware.eligible(manualFirmware,limit:limit))
                Text("Direct IP does not require Sony discovery. Confirm your console firmware yourself. A reachable listener alone does not verify jailbreak support.").font(.caption).foregroundStyle(.secondary)
                ForEach(results){console in
                    Button {
                        savedManual=false;savedIP=console.ip;savedHostID=console.info.hostID;savedFirmware=console.info.firmware;message="PS5 selected. Test the worker to verify compatibility."
                    } label:{
                        HStack {
                            VStack(alignment:.leading){
                                Text(ConsoleInfo.privacyDisplayName(console.info.name,enabled:privacyMode))
                                Text((privacyMode ? "Hidden" : console.ip)+" · "+(JBFirmware(console.info.firmware)?.description ?? "Unknown")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if savedIP==console.ip && savedHostID==console.info.hostID {Image(systemName:"checkmark")}
                        }
                    }.disabled(blocked || !JBFirmware.eligible(console.info.firmware,limit:limit))
                }
                Text("This selection is independent of your regular transfer PS5.").font(.caption).foregroundStyle(.secondary)
            }
            Section("Local worker") {
                Button("Test worker connection"){test()}.disabled(blocked || (savedIP.isEmpty && manualIP.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty))
                ForEach(checks){check in
                    VStack(alignment:.leading,spacing:4){
                        Label("\(check.service) · TCP \(check.port)",systemImage:check.passed ? "checkmark.circle" : "xmark.circle").foregroundStyle(check.passed ? Color.green : Color.orange)
                        Text(privacyMode ? (check.passed ? "Reachable" : "Not verified") : check.detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
                if !checks.isEmpty {
                    ShareLink(item:diagnosticReport){Label("Share worker diagnostics",systemImage:"square.and.arrow.up")}
                    Button("Copy diagnostic report"){UIPasteboard.general.string=diagnosticReport}
                }
                if running {ProgressView()}
                if !message.isEmpty {Text(model.localized(privacyMode ? "Hidden in Privacy mode" : message)).font(.caption).foregroundStyle(.secondary)}
                Toggle("Automatically deploy helper",isOn:$autoDeploy).disabled(blocked)
                Stepper("Payload port: \(loaderPort)",value:$loaderPort,in:1...65535).disabled(blocked)
                Toggle("Stop app-started helper after work",isOn:$autoStop).disabled(model.busy || running)
                Button("Start local helper"){model.startLocalHelper()}.disabled(model.busy || running || model.localConfig==nil)
                Button("Stop local helper",role:.destructive){model.stopLocalHelper()}.disabled(model.busy || running || model.localConfig==nil)
                Text(model.localized(privacyMode ? "Hidden in Privacy mode" : model.status)).font(.caption).foregroundStyle(.secondary)
                Text("The PS5 must already be jailbroken with a compatible ELF listener. Local save processing is experimental. Only helpers started by the app are stopped automatically.").font(.caption).foregroundStyle(.secondary)
            }
            }.listRowBackground(palette.card)
        }.garlicListBackground(palette.background).navigationTitle("Local JB Worker - Experimental").onAppear{draft=limit;manualIP=savedIP;manualFirmware=JBFirmware(savedFirmware)?.description ?? ""}
        .confirmationDialog("Confirm direct PS5 connection",isPresented:$confirmDirect,titleVisibility:.visible){
            Button("Connect to my jailbroken PS5"){direct()}
            Button("Cancel",role:.cancel){}
        } message:{Text("Use only your own jailbroken PS5. The IP and firmware are user supplied, not verified by Sony discovery. No payload is sent during this check.")}
        .onChange(of:savedIP){_,_ in model.localConfigurationChanged()}
        .onChange(of:savedHostID){_,_ in model.localConfigurationChanged()}
        .onChange(of:savedFirmware){_,_ in model.localConfigurationChanged()}
        .onChange(of:limit){_,_ in model.localConfigurationChanged()}
        .onChange(of:savedManual){_,_ in model.localConfigurationChanged()}
        .onChange(of:loaderPort){_,_ in checks=[];model.localConfigurationChanged()}
    }
    private func clearSelection(){savedIP="";savedHostID="";savedFirmware="";savedManual=false;checks=[]}
    private func scan(){
        let ip=manualIP.trimmingCharacters(in:.whitespacesAndNewlines)
        let cached=savedIP
        running=true;results=[];checks=[];message=""
        Task {
            defer{running=false}
            do {
                results=try await Task.detached(priority:.userInitiated){try LANDiscovery.scan(manualIP:ip.isEmpty ? nil : ip,cachedIP:cached.isEmpty ? nil : cached,responseWindow:6)}.value
                message=results.isEmpty ? "No Sony discovery response. Try Connect directly by IP with your PS5 firmware." : (results.contains{JBFirmware.eligible($0.info.firmware,limit:limit)} ? "Choose an eligible console." : "No console is within the firmware limit.")
            } catch{message=error.localizedDescription}
        }
    }
    private var diagnosticReport:String {
        if privacyMode {return "Diagnostic details hidden in Privacy Mode."}
        return (["GarlicTransfer local JB diagnostics","No payload sent. TCP reachability is not proof of jailbreak support."] +
          checks.map{"\($0.service) TCP \($0.port): \($0.passed ? "PASS" : "NOT VERIFIED") — "+$0.detail}).joined(separator:"\n")
    }
    private func direct(){
        let ip=manualIP.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let firmware=JBFirmware(manualFirmware),JBFirmware.eligible(firmware.description,limit:limit) else {message="Enter eligible PS5 firmware.";return}
        runChecks(ip:ip,firmware:firmware.description)
    }
    private func test(){
        let entered=manualIP.trimmingCharacters(in:.whitespacesAndNewlines)
        runChecks(ip:entered.isEmpty ? savedIP : entered,firmware:nil)
    }
    private func runChecks(ip:String,firmware:String?){
        guard let port=UInt16(exactly:loaderPort),port>0 else{message="Invalid payload port.";return}
        let deploy=autoDeploy
        running=true;checks=[];message=""
        Task {
            defer{running=false}
            do {
                checks=try await Task.detached(priority:.userInitiated){try LocalJBSession.diagnostics(ip:ip,loaderPort:port)}.value
                let worker=checks.contains{$0.service=="Local worker" && $0.passed}
                let listener=checks.contains{$0.service=="Payload listener" && $0.passed}
                if let firmware,worker || (deploy && listener){
                    savedIP=ip;savedHostID="";savedFirmware=firmware;savedManual=true
                }
                if worker {message="Compatible helper detected."}
                else if listener {message=deploy ? "Payload listener reachable. Start local helper to verify compatibility." : "Payload listener reachable. Enable automatic deployment or start the compatible helper manually."}
                else {message="No compatible worker or payload listener detected. Check the IP, local network access and PS5 listener."}
            } catch{message="Worker test failed: "+error.localizedDescription}
        }
    }
}
