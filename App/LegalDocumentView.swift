import SwiftUI

/// Local bundled documents remain available offline and before upstream merge.
struct LegalDocumentView:View {
    let document:String
    let title:String
    private var contents:String? {
        guard let url=Bundle.main.url(forResource:document,withExtension:document=="LICENSE" ? "txt" : "md"),
              let data=try? Data(contentsOf:url),data.count<=512*1024 else{return nil}
        return String(data:data,encoding:.utf8)
    }
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:14) {
                Text("Full document (English)").font(.caption).foregroundStyle(.secondary)
                if let contents {
                    // Preserve paragraphs and license wording. Native text uses
                    // system Dynamic Type and accessibility reading order.
                    ForEach(Array(contents.components(separatedBy:"\n\n").enumerated()),id:\.offset){_,paragraph in
                        Text(verbatim:paragraph).font(.body).foregroundStyle(Color(uiColor:.label))
                            .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                    }
                } else {
                    Text("Document unavailable. View the project repository.").font(.body)
                    Link("GarlicTransfer iOS GitHub",destination:URL(string:"https://github.com/jxz4y/GarlicTransfer-iOS")!)
                }
            }.padding().frame(maxWidth:.infinity,alignment:.leading)
        }.background(Color(uiColor:.systemBackground)).navigationTitle(LocalizedStringKey(title))
    }
}
