import Foundation

/// A GitHub handoff never places activity logs in a URL. Long descriptions
/// also stay on the clipboard rather than being silently truncated.
public struct BugReportDraft:Sendable {
    public let metadata:String
    public let description:String
    public let logs:String?
    public init(metadata:String,description:String,logs:String?=nil) {
        self.metadata=metadata;self.description=description;self.logs=logs
    }
    public var issueBody:String {
        let detail=description.trimmingCharacters(in:.whitespacesAndNewlines)
        let issueDescription=detail.isEmpty ? "<!-- Describe your issue here -->" : detail
        return [
            metadata,
            "### Issue Description\n"+issueDescription,
            "### Additional Information\n<!-- Optional screenshots or redacted logs. Review before posting publicly. -->"
        ].joined(separator:"\n\n")
    }
    public var clipboardBody:String {
        guard let logs,!logs.isEmpty else{return issueBody}
        // Indented code keeps arbitrary log text literal, including backticks.
        let literal=logs.components(separatedBy:"\n").map{"    "+$0}.joined(separator:"\n")
        return issueBody+"\n\nActivity log:\n\n"+literal
    }
    public struct Handoff:Sendable {
        public let url:URL
        public let copyRequired:Bool
    }
    private func url(body:String?)->URL? {
        var components=URLComponents()
        components.scheme="https"
        components.host="github.com"
        components.path="/jxz4y/GarlicTransfer-iOS/issues/new"
        var items=[URLQueryItem(name:"template",value:"bug_report.md"),URLQueryItem(name:"title",value:"[Bug] ")]
        if let body {items.append(URLQueryItem(name:"body",value:body))}
        components.queryItems=items
        return components.url
    }
    public func handoff(maximumURLBytes:Int=6000)->Handoff? {
        let hasLogs=logs?.isEmpty==false
        if let direct=url(body:issueBody),direct.absoluteString.utf8.count<=maximumURLBytes {
            return Handoff(url:direct,copyRequired:hasLogs)
        }
        let fallback=BugReportDraft(metadata:metadata,description:"")
        if let prepared=url(body:fallback.issueBody),prepared.absoluteString.utf8.count<=maximumURLBytes {
            return Handoff(url:prepared,copyRequired:true)
        }
        guard let basic=url(body:nil),basic.absoluteString.utf8.count<=maximumURLBytes else{return nil}
        return Handoff(url:basic,copyRequired:true)
    }
}
