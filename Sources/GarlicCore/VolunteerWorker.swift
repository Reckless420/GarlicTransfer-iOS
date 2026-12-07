import Foundation

/// Pinned official hosted worker; never send personal client credentials.
public enum VolunteerWorkerRelease {
    public static let version = "v1.7.5"
    public static let size = 231144
    public static let sha256 = "6de7ee28646b6bc1578365ee0c666f62d05e996f60f1a2e1d76e692e987c53bd"
    public static let url = URL(string:"https://github.com/earthonion/garlic-worker/releases/download/v1.7.5/garlic-worker-ps5.elf")!
    public static let loaderPort:UInt16 = 9021
    public static let killPort:UInt16 = 8088
    public static let personalPorts:[UInt16] = [9022,9023,9024]
    public static func matchesPayload(size:Int,digest:String,hasELFMagic:Bool)->Bool {
        size==Self.size && digest==sha256 && hasELFMagic
    }
}
public struct VolunteerWorkerReceipt:Codable,Equatable,Sendable {
    public let ip:String
    public let hostID:String
    public var delivered:Bool
    public init(ip:String,hostID:String,delivered:Bool=false) {
        self.ip=ip;self.hostID=hostID.lowercased();self.delivered=delivered
    }
    public func conflicts(ip:String,hostID:String)->Bool {
        self.ip==ip || (!self.hostID.isEmpty && self.hostID==hostID.lowercased())
    }
    public func allowsEmergencyStop(ip:String,hostID:String)->Bool {
        delivered && self.ip==ip && self.hostID==hostID.lowercased()
    }
}

/** Credential-free settings merge snippet for the official v1.7.5 worker. */
public struct VolunteerWorkerConfig:Equatable,Sendable {
    public let pollInterval:Int
    public let httpWorkers:Int
    public init(pollInterval:Int=60,httpWorkers:Int=1) {
        self.pollInterval=min(600,max(60,pollInterval))
        self.httpWorkers=min(8,max(1,httpWorkers))
    }
    public var settingsText:String {
        ["serverHost=garlicsaves.com","serverPort=80","connectionMode=http",
         "pollInterval=\(pollInterval)","httpConcurrentWorkers=\(httpWorkers)",
         "killPort=8088"].joined(separator:"\n")+"\n"
    }
}

public enum VolunteerConfigError:LocalizedError {
    case invalid
    public var errorDescription:String? {"Unsupported or invalid existing worker configuration. No settings were applied."}
}
public extension VolunteerWorkerConfig {
    static func existingSettings(_ data:Data)throws->VolunteerWorkerConfig {
        let parsed=try parseExisting(data),values=parsed.values
        // Both upstream options set HTTP concurrency. The last one wins.
        let concurrencyKey=parsed.lines.reversed().compactMap{line->String? in
            let key=String(line.prefix(while:{$0 != "="}))
            return ["httpConcurrentWorkers","concurrentWorkers"].contains(key) ? key : nil
        }.first
        let poll=Int(values["pollInterval"] ?? "60")
        let workers=Int(concurrencyKey.flatMap{values[$0]} ?? "1")
        guard let poll,let workers,(60...600).contains(poll),(1...8).contains(workers) else{throw VolunteerConfigError.invalid}
        return VolunteerWorkerConfig(pollInterval:poll,httpWorkers:workers)
    }
    func mergedExisting(_ data:Data)throws->Data {
        let parsed=try Self.parseExisting(data)
        var lines=parsed.lines.filter{line in
            let key=line.split(separator:"=",maxSplits:1,omittingEmptySubsequences:false).first.map(String.init) ?? ""
            return key != "pollInterval" && key != "httpConcurrentWorkers"
        }
        // The upstream parser accepts the last concurrency setting. Append after concurrentWorkers.
        while lines.last=="" {lines.removeLast()}
        lines += ["pollInterval=\(pollInterval)","httpConcurrentWorkers=\(httpWorkers)",""]
        let result=Data(lines.joined(separator:"\n").utf8)
        guard result.count<=4095,try Self.existingSettings(result)==self else{throw VolunteerConfigError.invalid}
        return result
    }
    private static func parseExisting(_ data:Data)throws->(lines:[String],values:[String:String]) {
        guard (1...4095).contains(data.count),let raw=String(data:data,encoding:.utf8),
              !raw.contains("\0") else{throw VolunteerConfigError.invalid}
        let normalized=raw.replacingOccurrences(of:"\r\n",with:"\n")
        guard !normalized.contains("\r") else{throw VolunteerConfigError.invalid}
        let lines=normalized.components(separatedBy:"\n")
        var values:[String:String]=[:]
        for line in lines where !line.isEmpty && !line.hasPrefix("#") && !line.hasPrefix(";") {
            let parts=line.split(separator:"=",maxSplits:1,omittingEmptySubsequences:false)
            guard parts.count==2 else{throw VolunteerConfigError.invalid}
            let key=String(parts[0]),value=String(parts[1]).trimmingCharacters(in:CharacterSet(charactersIn:" \t"))
            guard !key.isEmpty,key==key.trimmingCharacters(in:.whitespaces),values[key]==nil else{throw VolunteerConfigError.invalid}
            values[key]=value
        }
        guard (values["serverHost"] ?? "garlicsaves.com") == "garlicsaves.com",
              (values["serverPort"] ?? "80") == "80",
              ["http","0"].contains(values["connectionMode"] ?? "http"),
              (values["killPort"] ?? "8088") == "8088",
              let key=values["workerKey"],!key.isEmpty,key != "changeme" else{throw VolunteerConfigError.invalid}
        return (lines,values)
    }
}
