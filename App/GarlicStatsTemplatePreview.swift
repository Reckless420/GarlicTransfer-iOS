import SwiftUI
import Charts

/// Developer-only visual prototype. All numbers are fixed demonstration data.
/// It does not read the live stats store, execute web content or make requests.
@MainActor struct GarlicStatsTemplatePreview:View {
    @ObservedObject var updates:UpdateMonitor
    let accent:Color
    let surface:Color
    let background:Color
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var range:ActivityRange = .day
    @State private var refreshed=Date()

    private enum ActivityRange:String,CaseIterable {
        case hour="1H",day="24H",week="7D",month="30D"
        var values:[Int] {
            switch self {
            case .hour:return [22,35,28,43,52,34,62,49,76,54,63,56]
            case .day:return [28,22,18,15,20,32,44,56,71,65,49,55,78,86,68,59,72,91,80,63,55,72,64,56]
            case .week:return [48,62,51,78,65,85,72]
            case .month:return [23,35,28,36,41,39,58,48,62,52,42,68,72,59,75,68,81,75,91,82,71,94,86,70,81,92,75,82,65,77]
            }
        }
        var interval:TimeInterval {
            switch self {case .hour:return 300;case .day:return 3600;case .week,.month:return 86400}
        }
        var average:Double {Double(values.reduce(0,+))/Double(values.count)}
        var points:[Point] {
            values.enumerated().map { index,value in
                Point(id:index,date:Date(timeIntervalSince1970:1796428800-Double(values.count-1-index)*interval),value:value)
            }
        }
    }
    private struct Point:Identifiable {
        let id:Int
        let date:Date
        let value:Int
    }
    private struct Metric:Identifiable {
        let label:String
        let value:String
        let icon:String
        var id:String {label}
    }
    private struct Job:Identifiable {
        let label:String
        let value:Int
        var id:String {label}
    }
    private let metrics:[Metric]=[
        .init(label:"Queued",value:"6",icon:"square.stack"),
        .init(label:"Workers online",value:"118",icon:"cpu"),
        .init(label:"Total users",value:"56,730",icon:"person.2"),
        .init(label:"Online now",value:"73",icon:"waveform.path"),
        .init(label:"Users / day",value:"1,721",icon:"person.crop.circle"),
        .init(label:"Last 7 days",value:"160,790",icon:"calendar"),
        .init(label:"Saves / min",value:"56.0",icon:"bolt.fill"),
        .init(label:"Success rate",value:"97%",icon:"checkmark.shield"),
        .init(label:"Total jobs",value:"937,845",icon:"externaldrive")
    ]
    private let jobs:[Job]=[
        .init(label:"PPR Derive",value:435365),
        .init(label:"Decrypt",value:203534),
        .init(label:"Encrypt",value:181633),
        .init(label:"Resign",value:111789),
        .init(label:"Convert",value:2865),
        .init(label:"Create Save",value:2200)
    ]
    private var columns:[GridItem] {
        Array(repeating:GridItem(.flexible(),spacing:8),count:dynamicTypeSize.isAccessibilitySize ? 1 : 3)
    }
    private var panelShape:RoundedRectangle {RoundedRectangle(cornerRadius:14)}
    var body:some View {
        Group {
            if updates.developerUpdatesEnabled {
                ScrollView {
                    VStack(alignment:.leading,spacing:16) {
                        Label("Developer preview · sample data",systemImage:"eye")
                            .font(.caption.weight(.semibold)).foregroundStyle(accent)
                        HStack {
                            Label("Server online",systemImage:"circle.fill")
                                .foregroundStyle(.green)
                            Spacer()
                            Text("Last checked")+Text(": ")+Text(refreshed,style:.relative)
                        }.font(.caption).foregroundStyle(.secondary)
                        LazyVGrid(columns:columns,spacing:8) {
                            ForEach(metrics){metric in
                                VStack(alignment:.leading,spacing:6) {
                                    Image(systemName:metric.icon).font(.caption).foregroundStyle(accent)
                                        .accessibilityHidden(true)
                                    Text(metric.value).font(.headline.monospacedDigit())
                                        .foregroundStyle(accent).minimumScaleFactor(0.65).lineLimit(1)
                                    Text(LocalizedStringKey(metric.label)).font(.caption)
                                        .foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                                }.frame(maxWidth:.infinity,minHeight:88,alignment:.leading)
                                    .padding(10).background(surface,in:panelShape)
                                    .accessibilityElement(children:.combine)
                            }
                        }
                        activityPanel
                        VStack(alignment:.leading,spacing:12) {
                            Text("Jobs by operation").font(.headline)
                            ForEach(jobs){job in
                                VStack(alignment:.leading,spacing:5) {
                                    HStack {
                                        Text(LocalizedStringKey(job.label)).font(.subheadline)
                                        Spacer()
                                        Text(job.value,format:.number).font(.caption.monospacedDigit()).foregroundStyle(accent)
                                    }
                                    GeometryReader {geo in
                                        ZStack(alignment:.leading) {
                                            Capsule().fill(accent.opacity(0.12))
                                            Capsule().fill(accent).frame(width:geo.size.width*CGFloat(job.value)/435365)
                                        }
                                    }.frame(height:8).accessibilityHidden(true)
                                }.accessibilityElement(children:.combine)
                            }
                        }.padding(14).background(surface,in:panelShape)
                        Button {
                            refreshed=Date()
                        } label:{
                            Label("Refresh statistics",systemImage:"arrow.clockwise")
                                .frame(maxWidth:.infinity).padding(.vertical,5)
                        }.buttonStyle(.bordered).tint(accent)
                        Text("Simulated refresh · no network requests").font(.caption)
                            .foregroundStyle(.secondary).frame(maxWidth:.infinity)
                        Text("API dashboard concept · 5-minute cache").font(.caption)
                            .foregroundStyle(.secondary).frame(maxWidth:.infinity)
                    }.padding(14).frame(maxWidth:650).frame(maxWidth:.infinity)
                }.background(background.ignoresSafeArea())
            } else {
                ContentUnavailableView("Developer mode closed",systemImage:"lock")
            }
        }
        .navigationTitle("GarlicSaves Stats")
        .navigationBarTitleDisplayMode(.inline)
        .tint(accent)
        .onChange(of:updates.developerUpdatesEnabled){_,enabled in if !enabled {dismiss()}}
    }
    private var activityPanel:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Server activity").font(.headline)
            Text(range.average,format:.number.precision(.fractionLength(1)))
                .font(.system(size:30,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(accent)
            Text("Average saves per minute").font(.caption).foregroundStyle(.secondary)
            Picker("Time range",selection:$range) {
                ForEach(ActivityRange.allCases,id:\.self){item in Text(item.rawValue).tag(item)}
            }.pickerStyle(.segmented)
            Chart(range.points){point in
                BarMark(x:.value("Time",point.date),y:.value("Saves / min",point.value))
                    .foregroundStyle(accent.gradient).cornerRadius(2)
            }.chartYScale(domain:0...100)
                .chartYAxis {AxisMarks(position:.leading,values:[0,25,50,75,100])}
                .chartXAxis {
                    AxisMarks(values:.automatic(desiredCount:4)){value in
                        AxisGridLine()
                        AxisTick()
                        if range == .hour || range == .day {
                            AxisValueLabel(format:.dateTime.hour().minute())
                        } else {
                            AxisValueLabel(format:.dateTime.month(.abbreviated).day())
                        }
                    }
                }.frame(height:190)
                .accessibilityLabel("Sample server activity")
        }.padding(14).background(surface,in:panelShape)
    }
}
