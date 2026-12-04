import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct AppBuildVersion:Comparable,Sendable {
    public let version:String
    public let build:Int
    private let components:[Int]
    public init?(version:String,build:Int) {
        let parts=version.split(separator:".",omittingEmptySubsequences:false)
        let numbers=parts.compactMap{part in part.utf8.allSatisfy{(48...57).contains($0)} ? Int(part) : nil}
        guard parts.count==3,numbers.count==3,build>0 else{return nil}
        self.version=numbers.map(String.init).joined(separator:".")
        self.components=numbers;self.build=build
    }
    public init?(artifact:String) {
        let prefix="GarlicTransfer-iOS-prototype-unsigned-v"
        guard artifact.hasPrefix(prefix) else{return nil}
        let fields=artifact.dropFirst(prefix.count).components(separatedBy:"-b")
        guard fields.count==2,fields[1].utf8.allSatisfy({(48...57).contains($0)}),let build=Int(fields[1]) else{return nil}
        self.init(version:fields[0],build:build)
    }
    public var ipaFilename:String {"GarlicTransfer-iOS-\(version).ipa"}
    public init?(ipaFilename:String,build:Int) {
        let prefix="GarlicTransfer-iOS-"
        guard ipaFilename.hasPrefix(prefix),ipaFilename.hasSuffix(".ipa") else{return nil}
        let version=String(ipaFilename.dropFirst(prefix.count).dropLast(4))
        self.init(version:version,build:build)
        guard self.ipaFilename==ipaFilename else{return nil}
    }
    public static func <(lhs:Self,rhs:Self)->Bool {
        if lhs.components != rhs.components {return lhs.components.lexicographicallyPrecedes(rhs.components)}
        return lhs.build<rhs.build
    }
}
public struct AvailableAppBuild:Sendable {
    public let version:AppBuildVersion
    public let runID:Int64
    public let artifactID:Int64
    public let digest:String?
    public let size:Int64
    public let assetName:String
    public let tag:String
    public var isPrerelease:Bool = false
    public var page:URL {URL(string:"https://github.com/jxz4y/GarlicTransfer-iOS/releases/tag/\(tag)")!}
    public var downloadURL:URL {URL(string:"https://github.com/jxz4y/GarlicTransfer-iOS/releases/download/\(tag)/\(assetName)")!}
}
public enum InstalledReleaseStatus:Equatable,Sendable {
    case unknown, newerUnpublished, outdated, prerelease, current
    public static func resolve(installed:AppBuildVersion?,latest:AvailableAppBuild?)->Self {
        guard let installed,let latest else{return .unknown}
        if installed<latest.version {return .outdated}
        if latest.version<installed {return .newerUnpublished}
        return latest.isPrerelease ? .prerelease : .current
    }
}
private final class NoUpdateRedirect:NSObject,URLSessionTaskDelegate,@unchecked Sendable {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping @Sendable(URLRequest?)->Void){completionHandler(nil)}
}
public enum AppUpdateCheck {
    /// Never display raw server response bodies, credentials, or request headers.
    public static func failureMessage(status:Int,stage:String,rateRemaining:String?,retryAfter:String?,secondaryLimit:Bool=false)->String {
        if status==429 || (status==403 && (rateRemaining=="0" || retryAfter != nil || secondaryLimit)) {
            return "GitHub rate limit reached (HTTP \(status), \(stage)). Try again later."
        }
        switch status {
        case 401:return "GitHub token rejected (HTTP 401). Replace the invalid or expired token."
        case 403:return "GitHub access forbidden (HTTP 403, \(stage)). Grant Actions read-only permission for jxz4y/GarlicTransfer-iOS."
        case 404:return "GitHub resource not found or private access denied (HTTP 404, \(stage)). Verify the token's resource owner, selected repository and Actions read permission."
        default:return "Update check failed (GitHub HTTP \(status), \(stage))."
        }
    }
    private struct APIError:Decodable {let message:String}
    private struct Release:Decodable {
        struct Asset:Decodable {
            let id:Int64
            let name:String
            let state:String
            let digest:String?
            let size:Int64
        }
        let tag_name:String
        let draft:Bool
        let prerelease:Bool?
        let name:String?
        let assets:[Asset]
        var isPrerelease:Bool {
            prerelease == true || [name ?? "",tag_name].contains {
                $0.range(of:#"(?i)(?<![a-z])(alpha|beta)(?![a-z])"#,options:.regularExpression) != nil
            }
        }
    }
    /// Only accept release assets generated after the pre-public cleanup.
    public static func latestPublicBuild(_ data:Data)throws->AvailableAppBuild? {
        guard data.count<=4*1024*1024 else{throw WorkerError.invalid("Update list too large.")}
        let releases=try JSONDecoder().decode([Release].self,from:data)
        var best:AvailableAppBuild?
        for release in releases where !release.draft && release.tag_name.hasPrefix("ios-build-") {
            let suffix=release.tag_name.dropFirst("ios-build-".count)
            let fields=suffix.components(separatedBy:"-b")
            guard (1...2).contains(fields.count),let run=Int64(fields[0]),run>0,
                fields[0]==String(run) else{continue}
            let taggedBuild:Int?
            if fields.count==2 {
                guard let number=Int(fields[1]),number>=108,fields[1]==String(number) else{continue}
                taggedBuild=number
            } else {taggedBuild=nil}
            for asset in release.assets where asset.state=="uploaded" && asset.id>0 && asset.size>0 && asset.size<=128*1024*1024 {
                guard asset.name.hasSuffix(".ipa"),
                    let digest=asset.digest?.lowercased(),digest.range(of:"^sha256:[0-9a-f]{64}$",options:.regularExpression) != nil else{continue}
                let version:AppBuildVersion
                if let taggedBuild {
                    guard let parsed=AppBuildVersion(ipaFilename:asset.name,build:taggedBuild) else{continue}
                    version=parsed
                } else {
                    // Support previously published version/build filenames.
                    guard let parsed=AppBuildVersion(artifact:String(asset.name.dropLast(4))),parsed.build>=105,
                        asset.name=="GarlicTransfer-iOS-prototype-unsigned-v\(parsed.version)-b\(parsed.build).ipa" else{continue}
                    version=parsed
                }
                let candidate=AvailableAppBuild(version:version,runID:run,artifactID:asset.id,digest:digest,size:asset.size,assetName:asset.name,tag:release.tag_name,isPrerelease:release.isPrerelease)
                if best.map({$0.version<version || ($0.version==version && $0.isPrerelease && !candidate.isPrerelease) || ($0.version==version && $0.isPrerelease==candidate.isPrerelease && $0.runID<candidate.runID)}) ?? true {best=candidate}
            }
        }
        return best
    }
    public static func latest()async throws->AvailableAppBuild? {
        let config=URLSessionConfiguration.ephemeral
        OnlineNetworkSettings.apply(OnlineNetworkSettings.savedProxy,to:config)
        config.timeoutIntervalForRequest=15;config.timeoutIntervalForResource=30
        config.urlCache=nil;config.httpCookieStorage=nil;config.httpShouldSetCookies=false;config.urlCredentialStorage=nil
        let session=URLSession(configuration:config,delegate:NoUpdateRedirect(),delegateQueue:nil)
        defer{session.finishTasksAndInvalidate()}
        var req=URLRequest(url:URL(string:"https://api.github.com/repos/jxz4y/GarlicTransfer-iOS/releases?per_page=30")!)
        req.setValue("application/vnd.github+json",forHTTPHeaderField:"Accept")
        req.setValue("2022-11-28",forHTTPHeaderField:"X-GitHub-Api-Version")
        let (data,response)=try await session.data(for:req)
        guard let http=response as? HTTPURLResponse else{throw WorkerError.invalid("Invalid GitHub response")}
        if http.statusCode==404 {throw WorkerError.invalid("Public updates are not available yet.")}
        if http.statusCode==403 && http.value(forHTTPHeaderField:"X-RateLimit-Remaining")=="0" || http.statusCode==429 {
            throw WorkerError.invalid("GitHub rate limit reached. Try again later.")
        }
        guard http.statusCode==200 else{throw WorkerError.invalid("Public update check failed (HTTP \(http.statusCode)).")}
        return try latestPublicBuild(data)
    }
}
