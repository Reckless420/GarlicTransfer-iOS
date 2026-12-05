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
    @State private var detailedChecks:[DiagnosticCheck]=[]
    @State private var checkedAt:Date?
    @Environment(\.openURL) private var openURL
    @State private var confirmDirect=false
    @State private var draft=""
    @State private var manualIP=""
    @State private var results:[LocatedConsole]=[]
    @State private var workerAddresses:[String]=[]
    @State private var locating=false
    @State private var discoveryRows:[DiagnosticCheck]=[]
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
                Text("This is a console eligibility filter, not a guarantee of jailbreak support.").garlicFont(.caption).foregroundStyle(.secondary)
            }
            Section("JB PS5") {
                if !savedIP.isEmpty {
                    LabeledContent("Selected console",value:(privacyMode ? model.localized("Hidden in Privacy mode") : savedIP))
                    LabeledContent("Firmware",value:(JBFirmware(savedFirmware)?.description ?? "Unknown")+(savedManual ? " (user supplied)" : ""))
                    LabeledContent("Connection",value:savedManual ? "Direct IP" : "Sony discovery")
                    Button("Clear selection",role:.destructive){clearSelection();message=""}.disabled(blocked)
                }
                PrivacyTextField("PS5 IPv4 address (optional)",text:$manualIP).keyboardType(.numbersAndPunctuation).textInputAutocapitalization(.never).autocorrectionDisabled().disabled(blocked)
                Button(locating ? "Locating JB PS5…" : "Locate JB PS5"){scan()}.disabled(blocked)
                if locating {
                    ProgressView("Checking Sony discovery and compatible workers")
                    Text("Only private local addresses are checked. No payloads are sent.").garlicFont(.caption).foregroundStyle(.secondary)
                }
                TextField("PS5 firmware (e.g. 5.50)",text:$manualFirmware).keyboardType(.decimalPad).disabled(blocked)
                Button("Connect directly by IP"){confirmDirect=true}.disabled(blocked || manualIP.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || !JBFirmware.eligible(manualFirmware,limit:limit))
                Text("Direct IP does not require Sony discovery. Confirm your console firmware yourself. A reachable listener alone does not verify jailbreak support.").garlicFont(.caption).foregroundStyle(.secondary)
                ForEach(results){console in
                    Button {
                        savedManual=false;savedIP=console.ip;savedHostID=console.info.hostID;savedFirmware=console.info.firmware;message="PS5 selected. Test the worker to verify compatibility."
                    } label:{
                        HStack {
                            VStack(alignment:.leading){
                                Text(ConsoleInfo.privacyDisplayName(console.info.name,enabled:privacyMode))
                                Text((privacyMode ? "Hidden" : console.ip)+" · "+(JBFirmware(console.info.firmware)?.description ?? "Unknown")).font(.caption).foregroundStyle(.secondary)
                                Text(workerAddresses.contains(console.ip) ? "Sony discovery + compatible worker" : "Sony discovery · worker not verified").garlicFont(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if savedIP==console.ip && savedHostID==console.info.hostID {Image(systemName:"checkmark")}
                        }
                    }.disabled(blocked || !JBFirmware.eligible(console.info.firmware,limit:limit))
                }
                ForEach(workerAddresses.filter{ip in !results.contains(where:{$0.ip==ip})},id:\.self){ip in
                    Button {
                        if manualIP.trimmingCharacters(in:.whitespacesAndNewlines) != ip {
                            manualFirmware=ip==savedIP ? (JBFirmware(savedFirmware)?.description ?? "") : ""
                        }
                        manualIP=ip
                        if JBFirmware.eligible(manualFirmware,limit:limit){confirmDirect=true}
                        else{message="Compatible worker found. Enter its firmware, then connect directly."}
                    }label:{
                        HStack {
                            VStack(alignment:.leading){
                                Label("Compatible PS5 worker",systemImage:"checkmark.circle")
                                Text((privacyMode ? "Hidden" : ip)+" · Firmware confirmation required").garlicFont(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if savedIP==ip && savedManual{Image(systemName:"checkmark")}
                        }
                    }.disabled(blocked)
                }
                ForEach(discoveryRows){check in DiagnosticCheckRow(check:check)}
                Text("Automatic discovery checks Sony and the compatible worker independently. A worker-only result needs your confirmed firmware. If only the ELF listener is running, enter the IP manually.").garlicFont(.caption).foregroundStyle(.secondary)
                Text("This selection is independent of your regular transfer PS5.").garlicFont(.caption).foregroundStyle(.secondary)
            }
            Section("Local JB Worker diagnostics") {
                Text("Read-only checks. No helper is deployed and no save data is sent.").garlicFont(.caption).foregroundStyle(.secondary)
                if let checkedAt {LabeledContent("Last checked",value:checkedAt.formatted(date:.omitted,time:.standard))}
                Button("Run all JB diagnostics"){test()}.disabled(blocked || (savedIP.isEmpty && manualIP.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty))
                ForEach(detailedChecks){check in DiagnosticCheckRow(check:check)}
                if checks.isEmpty {
                    Text("TCP \(loaderPort) · Payload listener")
                    Text("TCP 9022 · Local Oracle")
                    Text("TCP 9023 · Local worker")
                    Text("TCP 9024 · Helper shutdown")
                }
                ForEach(checks){check in
                    VStack(alignment:.leading,spacing:4){
                        Label("\(check.service) · TCP \(check.port)",systemImage:check.passed ? "checkmark.circle" : "xmark.circle").foregroundStyle(check.passed ? Color.green : Color.orange)
                        Text(model.localized(privacyMode ? (check.passed ? "Reachable" : "Not verified") : check.detail)).garlicFont(.caption).foregroundStyle(.secondary)
                    }
                }
                if !discoveryRows.isEmpty || !checks.isEmpty || !detailedChecks.isEmpty {
                    if !checks.isEmpty || !detailedChecks.isEmpty {Text(TesterDiagnosticsStore.jbAdvice(checks:checks,rows:detailedChecks)).garlicFont(.subheadline).foregroundStyle(.secondary)}
                    ShareLink(item:diagnosticReport){Label("Share worker diagnostics",systemImage:"square.and.arrow.up")}
                    Button("Copy diagnostic report"){UIPasteboard.general.string=diagnosticReport}
                }
                if running {ProgressView()}
                if !message.isEmpty {Text(model.localized(privacyMode ? "Hidden in Privacy mode" : message)).garlicFont(.caption).foregroundStyle(.secondary)}
                Button("Open iOS app settings"){if let url=URL(string:UIApplication.openSettingsURLString){openURL(url)}}
                Text("A successful response confirms network access; missing replies do not prove permission was denied. Oracle and shutdown TCP checks do not execute operations.").garlicFont(.caption).foregroundStyle(.secondary)
            }
            Section("Local worker controls") {
                Toggle("Automatically deploy helper",isOn:$autoDeploy).disabled(blocked)
                Stepper("Payload port: \(loaderPort)",value:$loaderPort,in:1...65535).disabled(blocked)
                Toggle("Stop app-started helper after work",isOn:$autoStop).disabled(model.busy || running)
                Button("Start local helper"){model.startLocalHelper()}.disabled(model.busy || running || model.localConfig==nil)
                Button("Stop local helper",role:.destructive){model.stopLocalHelper()}.disabled(model.busy || running || model.localConfig==nil)
                Text(model.localized(privacyMode ? "Hidden in Privacy mode" : model.status)).garlicFont(.caption).foregroundStyle(.secondary)
                Text("The PS5 must already be jailbroken with a compatible ELF listener. Local save processing is experimental. Only helpers started by the app are stopped automatically.").garlicFont(.caption).foregroundStyle(.secondary)
            }
            Section("Local JB testing & reports") {
                NavigationLink {TesterDiagnosticsView(model:model,localJB:true)} label:{
                    Label("Local JB Tester Diagnostics",systemImage:"stethoscope")
                }
                Text("Run the connection diagnostics above first. Then test a disposable save or prepare a bug report here.").garlicFont(.caption).foregroundStyle(.secondary)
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
        .onChange(of:loaderPort){_,_ in checks=[];detailedChecks=[];checkedAt=nil;model.localConfigurationChanged()}
    }
    private func clearSelection(){savedIP="";savedHostID="";savedFirmware="";savedManual=false;checks=[];detailedChecks=[];checkedAt=nil;workerAddresses=[];results=[];discoveryRows=[]}
    private func scan(){
        let ip=manualIP.trimmingCharacters(in:.whitespacesAndNewlines)
        let cached=savedIP
        let started=Date()
        running=true;locating=true;results=[];workerAddresses=[];discoveryRows=[];checks=[];detailedChecks=[];checkedAt=nil;message=""
        TesterDiagnosticsStore.shared.add("Combined Sony and local worker discovery started")
        Task {
            defer{running=false;locating=false;checkedAt=Date()}
            let result=await Task.detached(priority:.userInitiated){ () -> ([LocatedConsole],[String],[DiagnosticCheck]) in
                let manual=ip.isEmpty ? nil : ip
                let preferred=cached.isEmpty ? nil : cached
                var sony:[LocatedConsole]=[]
                var workers:[String]=[]
                var rows:[DiagnosticCheck]=[]
                do{
                    sony=try LANDiscovery.scan(manualIP:manual,cachedIP:preferred,responseWindow:6)
                    rows.append(.init(title:"Sony discovery",state:sony.isEmpty ? "Warning" : "Pass",detail:"\(sony.count) response(s); worker discovery runs separately."))
                }catch{
                    rows.append(.init(title:"Sony discovery",state:"Warning",detail:PrivacyText.redact(error.localizedDescription)))
                }
                TesterDiagnosticsStore.emit("Sony discovery finished with \(sony.count) response(s); checking compatible workers")
                do{
                    let result=try LocalJBSession.discoverWorkers(manualIP:manual,cachedIP:preferred,sonyIPs:sony.map(\.ip))
                    workers=result.addresses
                    rows.append(.init(title:"Compatible worker discovery",state:workers.isEmpty ? "Warning" : "Pass",detail:"\(workers.count) valid worker greeting(s) across \(result.attempted) local address(es)."))
                }catch{
                    rows.append(.init(title:"Compatible worker discovery",state:"Fail",detail:PrivacyText.redact(error.localizedDescription)))
                }
                return (sony,workers,rows)
            }.value
            results=result.0;workerAddresses=result.1;discoveryRows=result.2
            TesterDiagnosticsStore.shared.capture("Local JB discovery",rows:discoveryRows,started:started)
            if !workerAddresses.isEmpty {
                message="Compatible worker found. Choose your console and confirm firmware if required."
            }else if results.contains(where:{JBFirmware.eligible($0.info.firmware,limit:limit)}) {
                message="Sony discovery found an eligible console. Select it, then test the worker."
            }else if !results.isEmpty {
                message="No Sony-discovered console is within the firmware limit."
            }else{
                message="No Sony reply or compatible worker found. If the ELF listener is running, enter the PS5 IP and firmware and use Connect directly by IP."
            }
        }
    }
    private var diagnosticReport:String {
        let header=["GarlicTransfer local JB diagnostics","Build: "+AppBuild.display,"iOS "+UIDevice.current.systemVersion,
                    "Checked: "+(checkedAt?.formatted(date:.abbreviated,time:.standard) ?? "Not run"),
                    "No payload sent. TCP reachability is not proof of jailbreak support."]
        return (header + discoveryRows.map{"\($0.title): \($0.state) — "+$0.detail} + detailedChecks.map{"\($0.title): \($0.state) — "+$0.detail} +
          checks.map{"\($0.service) TCP \($0.port): \($0.passed ? "PASS" : "NOT VERIFIED") — "+(privacyMode ? ($0.passed ? "Reachable" : "Not verified") : $0.detail)}).joined(separator:"\n")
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
        let enteredFirmware=firmware ?? (manualFirmware.isEmpty ? savedFirmware : manualFirmware)
        let maximum=limit
        let selectedHost=savedHostID
        let selectedIP=savedIP
        let started=Date()
        TesterDiagnosticsStore.shared.add("JB checks started; Sony discovery window up to 6 seconds")
        running=true;checks=[];detailedChecks=[];message=""
        Task {
            defer{running=false;checkedAt=Date()}
            let result=await Task.detached(priority:.userInitiated){ () -> ([DiagnosticCheck],[LocalJBPortResult]) in
                var rows:[DiagnosticCheck]=[]
                let helper=LocalJBSession.bundledHelperStatus()
                rows.append(.init(title:"Bundled helper",state:helper.0 ? "Pass" : "Fail",detail:helper.1))
                rows.append(.init(title:"Auto-deploy",state:"Info",detail:deploy ? "Enabled" : "Disabled"))
                let entered=JBFirmware(enteredFirmware)
                rows.append(.init(title:"Entered firmware eligibility",state:entered == nil ? "Not tested" : (JBFirmware.eligible(enteredFirmware,limit:maximum) ? "Pass" : "Fail"),detail:(entered?.description ?? "Not provided")+" / maximum "+maximum+" (user input; not proof of JB support)"))
                do {
                    let (local,mask)=try LANDiscovery.wifi()
                    rows.append(.init(title:"Private IPv4 Wi-Fi",state:"Pass",detail:"Supported local Wi-Fi interface available."))
                    guard let peer=IPv4DiscoveryScope.parse(ip),IPv4DiscoveryScope.allowed(peer,local:local,mask:mask) else{
                        rows.append(.init(title:"PS5 address / subnet",state:"Fail",detail:"Enter a different private IPv4 address on the same subnet."))
                        return (rows,[])
                    }
                    rows.append(.init(title:"PS5 address / subnet",state:"Pass",detail:"Address is on the supported local subnet; reachability not yet verified."))
                }catch{
                    rows.append(.init(title:"Private IPv4 Wi-Fi",state:"Fail",detail:"No supported private Wi-Fi interface."))
                    return (rows,[])
                }
                var sonyReply=false
                do{
                    let found=try LANDiscovery.scan(manualIP:ip,cachedIP:nil,responseWindow:6)
                    if let console=found.first{
                        sonyReply=true
                        rows.append(.init(title:"Sony UDP discovery",state:"Pass",detail:"PS5 response received."))
                        rows.append(.init(title:"Reported firmware",state:JBFirmware.eligible(console.info.firmware,limit:maximum) ? "Pass" : "Fail",detail:(JBFirmware(console.info.firmware)?.description ?? "Unrecognized")+" / maximum "+maximum))
                        if ip==selectedIP && !selectedHost.isEmpty {
                            let match=console.info.hostID.caseInsensitiveCompare(selectedHost) == .orderedSame
                            rows.append(.init(title:"Saved console identity",state:match ? "Pass" : "Fail",detail:match ? "Matches saved console" : "Console identity changed; select it again."))
                        }
                    }else{rows.append(.init(title:"Sony UDP discovery",state:"Warning",detail:"No response; direct IP can still work."))}
                }catch{rows.append(.init(title:"Sony UDP discovery",state:"Warning",detail:"Discovery failed; check Local Network permission."))}
                let ports=(try? LocalJBSession.diagnostics(ip:ip,loaderPort:port)) ?? []
                let network=sonyReply || ports.contains{$0.passed}
                rows.append(.init(title:"Local Network access / reachability",state:network ? "Pass" : "Warning",detail:network ? "At least one PS5 service responded." : "No verified response. Check iOS Local Network permission, IP, PS5 state and router isolation. Permission itself cannot be read directly."))
                if ports.isEmpty{rows.append(.init(title:"Worker port checks",state:"Not tested",detail:"Network prerequisites changed or connection checks could not start."))}
                return (rows,ports)
            }.value
            detailedChecks=result.0;checks=result.1
            let rows=detailedChecks + checks.map{DiagnosticCheck(title:"\($0.service) TCP \($0.port)",state:$0.passed ? "Pass" : "Warning",detail:$0.detail)}
            TesterDiagnosticsStore.shared.capture("Local JB",rows:rows,started:started)
            do {
                let worker=checks.contains{$0.service=="Local worker" && $0.passed}
                let listener=checks.contains{$0.service=="Payload listener" && $0.passed}
                if let firmware,worker || (deploy && listener){
                    savedIP=ip;savedHostID="";savedFirmware=firmware;savedManual=true
                }
                if worker {message="Compatible helper detected."}
                else if listener {message=deploy ? "Payload listener reachable. Start local helper to verify compatibility." : "Payload listener reachable. Enable automatic deployment or start the compatible helper manually."}
                else {message="No compatible worker or payload listener detected. Check the IP, local network access and PS5 listener."}
            }
        }
    }
}
