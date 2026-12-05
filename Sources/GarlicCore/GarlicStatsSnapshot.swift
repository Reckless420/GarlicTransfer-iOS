import Foundation

/// Public aggregate snapshot. HTML is parsed as inert text, never executed.
public struct GarlicStatsSnapshot:Codable,Sendable {
    public enum Metric:String,CaseIterable,Sendable {
        case queued="Queued",workers="Workers online",users="Users",online="Online now"
        case daily="Users / day",weekly="Last 7 days",rate="Saves / min",success="Success rate",total="Total jobs"
    }
    public struct Operation:Codable,Identifiable,Sendable {
        public let name:String
        public let done:Int
        public let failed:Int
        public let total:Int
        public var id:String {name}
    }
    public let fetchedAt:Date
    public let values:[String:String]
    public let operations:[Operation]
    public func value(_ metric:Metric)->String? {values[metric.rawValue]}
    public static func parse(_ html:String,now:Date=Date())throws->Self {
        func replace(_ input:String,_ pattern:String,_ with:String)->String {
            input.replacingOccurrences(of:pattern,with:with,options:.regularExpression)
        }
        func clean(_ input:String)->String {
            var s=replace(input,#"(?is)<!--.*?-->|<(script|style|template|noscript)\b[^>]*>.*?</\1\s*>"#," ")
            s=replace(s,#"(?s)<[^>]*>"#," ")
            for entity in ["&nbsp;","&#160;","&#8239;","&#x202f;","&thinsp;"] {s=s.replacingOccurrences(of:entity,with:" ",options:.caseInsensitive)}
            return replace(s,#"\s+"#," ").trimmingCharacters(in:.whitespacesAndNewlines)
        }
        func matches(_ text:String,_ pattern:String)->[[String]] {
            guard let regex=try? NSRegularExpression(pattern:pattern,options:[.caseInsensitive,.dotMatchesLineSeparators]) else{return []}
            return regex.matches(in:text,range:NSRange(text.startIndex...,in:text)).map { match in
                (0..<match.numberOfRanges).map { index in
                    Range(match.range(at:index),in:text).map {String(text[$0])} ?? ""
                }
            }
        }
        func integer(_ s:String)->Int? {
            Int(s.replacingOccurrences(of:",",with:"").replacingOccurrences(of:" ",with:""))
        }
        let text=clean(html)
        var values:[String:String]=[:]
        for metric in Metric.allCases {
            let label=NSRegularExpression.escapedPattern(for:metric.rawValue)
            let pattern=#"(?<![\w.,])([0-9]+(?:[, ][0-9]{3})*(?:\.[0-9]+)?%?)\s*"#+label+#"(?![\w/])"#
            if let match=matches(text,pattern).first,match.count>1 {
                values[metric.rawValue]=match[1]
            }
        }
        guard values.count==Metric.allCases.count else {
            throw WorkerError.invalid("Statistics page format changed.")
        }
        var operations:[Operation]=[],seen=Set<String>()
        for row in matches(html,#"<tr\b[^>]*>(.*?)</tr\s*>"#) {
            let cells=matches(row[1],#"<td\b[^>]*>(.*?)</td\s*>"#).map{clean($0[1])}
            guard cells.count==5, cells[0].range(of:#"^[a-zA-Z0-9_-]{1,48}$"#,options:.regularExpression) != nil,
                  let done=integer(cells[1]),let failed=integer(cells[2]),let total=integer(cells[3]),
                  done>=0,failed>=0,total>=done,total>=failed,seen.insert(cells[0]).inserted else{continue}
            operations.append(.init(name:cells[0],done:done,failed:failed,total:total))
        }
        return .init(fetchedAt:now,values:values,operations:Array(operations.prefix(40)))
    }
}
