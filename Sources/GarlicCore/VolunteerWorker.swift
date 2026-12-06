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
