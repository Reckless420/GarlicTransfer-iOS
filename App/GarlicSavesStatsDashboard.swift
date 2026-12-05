import SwiftUI
import Charts
import GarlicCore

@MainActor private final class GarlicStatsStore:ObservableObject {
    static let shared=GarlicStatsStore()
    private static let cacheKey="garlic.stats.snapshot.v1"
    private static let attemptKey="garlic.stats.lastAttempt.v1"
    private let url=URL(string:"https://garlicsaves.com/stats")!
    @Published private(set) var snapshot:GarlicStatsSnapshot?
    @Published private(set) var loading=false
    @Published private(set) var unavailable=false
    private var lastAttempt:Date?
    private init(){
        if let data=UserDefaults.standard.data(forKey:Self.cacheKey) {
            snapshot=try? JSONDecoder().decode(GarlicStatsSnapshot.self,from:data)
        }
        lastAttempt=UserDefaults.standard.object(forKey:Self.attemptKey) as? Date
    }
    func refreshAllowed(at now:Date)->Bool {
        guard !loading else{return false}
        guard let lastAttempt else{return true}
        let elapsed=now.timeIntervalSince(lastAttempt)
        return elapsed>=300 || elapsed<0
    }
    func refresh()async {
        guard refreshAllowed(at:Date()) else{return}
        let start=Date()
        lastAttempt=start;UserDefaults.standard.set(start,forKey:Self.attemptKey)
        loading=true;unavailable=false
        defer{loading=false}
        let configuration=URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies=false
        configuration.httpCookieStorage=nil
        configuration.urlCredentialStorage=nil
        configuration.timeoutIntervalForRequest=20
        configuration.timeoutIntervalForResource=25
        let session=URLSession(configuration:configuration)
        defer{session.invalidateAndCancel()}
        do {
            let (data,response)=try await session.data(from:url)
            guard let http=response as? HTTPURLResponse,http.statusCode==200,
                  http.url?.scheme=="https",
                  ["garlicsaves.com","www.garlicsaves.com"].contains(http.url?.host?.lowercased() ?? ""),
                  http.url?.path=="/stats" || http.url?.path=="/stats/",
                  data.count<=2*1024*1024,let html=String(data:data,encoding:.utf8) else{
                unavailable=true;return
            }
            let result=try await Task.detached(priority:.utility){try GarlicStatsSnapshot.parse(html)}.value
            try Task.checkCancellation()
            snapshot=result
            if let encoded=try? JSONEncoder().encode(result){UserDefaults.standard.set(encoded,forKey:Self.cacheKey)}
        } catch is CancellationError {} catch {unavailable=true}
    }
}

@MainActor struct GarlicSavesStatsDashboard:View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var store=GarlicStatsStore.shared
    @State private var showHistory=false
    @State private var now=Date()
    private let timer=Timer.publish(every:15,on:.main,in:.common).autoconnect()
    private let columns=[GridItem(.adaptive(minimum:100),spacing:8)]
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16) {
                    if let snapshot=store.snapshot {
                        LazyVGrid(columns:columns,spacing:8) {
                            ForEach(GarlicStatsSnapshot.Metric.allCases,id:\.rawValue){metric in
                                VStack(alignment:.leading,spacing:5) {
                                    Text(snapshot.value(metric) ?? "—").font(.headline.monospacedDigit()).foregroundStyle(Color.accentColor)
                                        .minimumScaleFactor(0.65).lineLimit(1)
                                    Text(LocalizedStringKey(metric.rawValue)).font(.caption).foregroundStyle(.secondary)
                                }.frame(maxWidth:.infinity,alignment:.leading).padding(12)
                                    .background(.thinMaterial,in:RoundedRectangle(cornerRadius:12))
                            }
                        }
                        LabeledContent("Last checked") {Text(snapshot.fetchedAt,style:.relative)}
                            .font(.caption).foregroundStyle(.secondary)
                        if now.timeIntervalSince(snapshot.fetchedAt)>=300 {
                            Label("Cached statistics",systemImage:"clock").font(.caption).foregroundStyle(.secondary)
                        }
                        if !snapshot.operations.isEmpty {
                            Text("Jobs by operation").font(.headline)
                            Chart(Array(snapshot.operations.sorted{$0.total>$1.total}.prefix(10))) {op in
                                BarMark(x:.value("Total jobs",op.total),y:.value("Operation",op.name))
                                    .foregroundStyle(Color.accentColor)
                            }.frame(height:CGFloat(min(10,snapshot.operations.count))*34+38)
                            Text("Stats by operation").font(.headline)
                            ForEach(snapshot.operations){op in
                                VStack(alignment:.leading,spacing:4) {
                                    HStack {Text(op.name);Spacer();Text(op.total,format:.number).monospacedDigit()}
                                    HStack {
                                        Text("Done: \(op.done.formatted())")
                                        Spacer()
                                        Text("Failed: \(op.failed.formatted())")
                                    }.font(.caption).foregroundStyle(.secondary)
                                }.padding(10).background(.thinMaterial,in:RoundedRectangle(cornerRadius:9))
                            }
                        }
                    } else if store.loading {
                        ProgressView("Loading statistics…").frame(maxWidth:.infinity).padding()
                    } else {
                        Text("Statistics unavailable").font(.headline)
                    }
                    if store.unavailable {
                        Text("Unable to load statistics. Cached values are kept when available.").font(.caption).foregroundStyle(.orange)
                    }
                    Button {Task{await store.refresh()}} label:{
                        Label("Refresh statistics",systemImage:"arrow.clockwise").frame(maxWidth:.infinity)
                    }.buttonStyle(.bordered).disabled(!store.refreshAllowed(at:now))
                    Text("Refresh available every 5 minutes. No background polling.").font(.caption).foregroundStyle(.secondary)
                    Button {showHistory=true} label:{
                        Label("View historical activity",systemImage:"chart.bar.xaxis").frame(maxWidth:.infinity)
                    }.buttonStyle(.bordered)
                    Link("Open official statistics",destination:URL(string:"https://garlicsaves.com/stats")!)
                        .font(.caption)
                }.padding()
            }.navigationTitle("GarlicSaves Stats").navigationBarTitleDisplayMode(.inline)
                .toolbar{ToolbarItem(placement:.cancellationAction){Button("Done"){dismiss()}}}
                .sheet(isPresented:$showHistory){GarlicSavesStatsBrowser()}
                .task{await store.refresh()}
                .onReceive(timer){now=$0}
        }
    }
}
