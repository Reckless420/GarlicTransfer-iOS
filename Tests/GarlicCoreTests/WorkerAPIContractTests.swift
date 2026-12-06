import Foundation
import XCTest
@testable import GarlicCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

private final class ContractURLProtocol:URLProtocol {
    private static let lock=NSLock()
    private static var routes:[String:(URLRequest)->(Int,[String:String],Data)?]=[:]

    static func set(_ host:String,_ route:((URLRequest)->(Int,[String:String],Data)?)?) {
        lock.withLock {routes[host]=route}
    }
    override class func canInit(with request:URLRequest)->Bool {true}
    override class func canonicalRequest(for request:URLRequest)->URLRequest {request}
    override func startLoading() {
        guard let url=request.url,let host=url.host,
              let route=Self.lock.withLock({Self.routes[host]}) else {
            client?.urlProtocol(self,didFailWithError:URLError(.unsupportedURL))
            return
        }
        guard let (code,headers,body)=route(request) else {
            client?.urlProtocol(self,didFailWithError:URLError(.networkConnectionLost))
            return
        }
        client?.urlProtocol(self,didReceive:HTTPURLResponse(url:url,statusCode:code,httpVersion:nil,headerFields:headers)!,cacheStoragePolicy:.notAllowed)
        if !body.isEmpty {client?.urlProtocol(self,didLoad:body)}
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

private final class RequestCounter:@unchecked Sendable {
    private let lock=NSLock()
    private var count=0
    func add() {lock.withLock{count+=1}}
    var value:Int {lock.withLock{count}}
}

final class WorkerAPIContractTests:XCTestCase {
    func testAuthorizationResponsePolicyAndExpiry()throws {
        for (status,error):(Int,DeviceAuthorizationError) in [(400,.invalidRequest),(403,.denied),(404,.missingCode),(410,.expiredCode)] {
            XCTAssertThrowsError(try WorkerAuthorizationPolicy.poll(status:status,interval:3,retryAfter:nil)) {
                XCTAssertEqual($0 as? DeviceAuthorizationError,error)
            }
        }
        for (status,header,expected):(Int,String?,TimeInterval) in [(202,nil,5),(429,nil,5),(429,"60",60)] {
            guard case .wait(let seconds)=try WorkerAuthorizationPolicy.poll(status:status,interval:5,retryAfter:header) else {
                return XCTFail("Expected another poll")
            }
            XCTAssertEqual(seconds,expected)
        }
        let now=Date()
        XCTAssertThrowsError(try WorkerAuthorizationPolicy.nextPoll(now:now,wait:3,deadline:now.addingTimeInterval(2)))
    }

    func testAuthorizationCancelledBeforePolling()async throws {
        let code=try JSONDecoder().decode(DeviceCode.self,from:Data(#"{"device_code":"x","user_code":"y","verification_uri":"https://example.test","interval":3}"#.utf8))
        let client=WorkerClient()
        let task=Task {try await client.waitForAuthorization(code)}
        task.cancel()
        do {_=try await task.value; XCTFail("Expected cancellation")}
        catch is CancellationError {}
    }

    func testDeviceAndSubmissionLimits()async throws {
        let limits=WorkerAPILimits()
        let origin=URL(string:"https://limits.example.test")!,now=Date()
        for _ in 0..<20 {try await limits.reserveDeviceCode(origin:origin,now:now)}
        do {try await limits.reserveDeviceCode(origin:origin,now:now);XCTFail("Expected local request limit")}
        catch {XCTAssertEqual(error as? DeviceAuthorizationError,.requestLimit)}
        try await limits.reserveDeviceCode(origin:origin,now:now.addingTimeInterval(3600))
        _=await limits.throttleSubmission(origin:origin,retryAfter:"60",now:now)
        do {try await limits.checkSubmission(origin:origin,now:now);XCTFail("Expected submission cooldown")}
        catch let error as WorkerSubmissionRateLimit {XCTAssertEqual(error.retryAfter,60,accuracy:0.01)}
        try await limits.checkSubmission(origin:origin,now:now.addingTimeInterval(60))
    }

    func testReplacementCredentialsRequireOriginalIdentityAndKnownJobs()throws {
        let old=Credentials(worker_key:"old",installation_id:"1",username:"owner")
        let same=Credentials(worker_key:"new",installation_id:"1",username:"owner")
        let replacement=Credentials(worker_key:"new",installation_id:"2",username:"owner")
        let other=Credentials(worker_key:"new",installation_id:"1",username:"other")
        XCTAssertFalse(try WorkerReauthorization.requiresJobVerification(previous:old,replacement:same,hasBoundWork:true,hasUnidentifiedWork:true))
        XCTAssertTrue(try WorkerReauthorization.requiresJobVerification(previous:old,replacement:replacement,hasBoundWork:true,hasUnidentifiedWork:false))
        XCTAssertThrowsError(try WorkerReauthorization.requiresJobVerification(previous:old,replacement:replacement,hasBoundWork:true,hasUnidentifiedWork:true))
        XCTAssertThrowsError(try WorkerReauthorization.requiresJobVerification(previous:old,replacement:other,hasBoundWork:true,hasUnidentifiedWork:false))
    }

    private func client(_ route:@escaping (URLRequest)->(Int,[String:String],Data)?) -> (WorkerClient,String) {
        let host=UUID().uuidString.lowercased()+".test"
        ContractURLProtocol.set(host,route)
        let configuration=URLSessionConfiguration.ephemeral
        configuration.protocolClasses=[ContractURLProtocol.self]
        return (WorkerClient(origin:URL(string:"https://"+host)!,configuration:configuration),host)
    }

    func testOversizedJSONWithoutContentLengthStopsDuringReceipt()async {
        let (worker,host)=client{_ in (200,[:],Data(count:65537))}
        defer{ContractURLProtocol.set(host,nil)}
        do {try await worker.testConnection();XCTFail("Expected a bounded response")}
        catch {XCTAssertTrue(error.localizedDescription.contains("size limit"))}
        XCTAssertFalse(WorkerJSONReply.fits(received:0,incoming:0,expected:65537,limit:65536))
    }

    func testInterruptedChunkDoesNotReplayOrFinalize()async throws {
        let chunks=RequestCounter()
        let (worker,host)=client { request in
            switch request.url?.path {
            case "/api/upload/init":
                return (200,[:],Data(#"{"upload_id":"550e8400-e29b-41d4-a716-446655440000"}"#.utf8))
            case "/api/upload/550e8400-e29b-41d4-a716-446655440000/chunk/0":
                chunks.add()
                return nil
            default:
                XCTFail("Unexpected request after interrupted chunk")
                return nil
            }
        }
        defer{ContractURLProtocol.set(host,nil)}
        let source=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertTrue(FileManager.default.createFile(atPath:source.path,contents:nil))
        defer{try? FileManager.default.removeItem(at:source)}
        let handle=try FileHandle(forWritingTo:source)
        try handle.truncate(atOffset:UInt64(WorkerClient.maxInput+1))
        try handle.close()
        do {_=try await worker.submit(operation:.decrypt,account:"",file:source,key:"dummy");XCTFail("Expected incomplete upload")}
        catch {XCTAssertTrue(error.localizedDescription.contains("No job was submitted"))}
        XCTAssertEqual(chunks.value,1)
    }

    func testAmbiguousPPRPostIsSentOnce()async {
        let posts=RequestCounter()
        let (worker,host)=client { request in
            posts.add()
            XCTAssertEqual(request.httpMethod,"POST")
            return (201,[:],Data(#"{"job_token":"no-id"}"#.utf8))
        }
        defer{ContractURLProtocol.set(host,nil)}
        do {
            _=try await worker.derivePairingKeys(client:Data(count:16),server:Data(count:16),key:"dummy",deadline:Date().addingTimeInterval(10),report:{_ in})
            XCTFail("Expected an unconfirmed submission")
        } catch {
            if case WorkerError.submissionUnconfirmed=error {} else {XCTFail("Unexpected error: "+error.localizedDescription)}
        }
            XCTAssertEqual(posts.value,1)
    }

    func testPPRRateLimitProtectsSaveSubmissionOnSameOrigin()async {
        let posts=RequestCounter()
        let (worker,host)=client { request in
            posts.add()
            XCTAssertEqual(request.url?.path,"/api/v1/jobs")
            return (429,["Retry-After":"60"],Data())
        }
        defer{ContractURLProtocol.set(host,nil)}
        do {
            _=try await worker.derivePairingKeys(client:Data(count:16),server:Data(count:16),key:"dummy",deadline:Date().addingTimeInterval(10),report:{_ in})
            XCTFail("Expected rate limit")
        } catch {XCTAssertTrue(error is WorkerSubmissionRateLimit)}
        do {
            _=try await worker.submit(operation:.decrypt,account:"",file:FileManager.default.temporaryDirectory,key:"dummy")
            XCTFail("Expected shared cooldown before save preparation")
        } catch {XCTAssertTrue(error is WorkerSubmissionRateLimit)}
        XCTAssertEqual(posts.value,1)
    }

    func testAdaptiveSavePollingResetsOnProgress()throws {
        func status(_ json:String)throws->JobStatus {try JSONDecoder().decode(JobStatus.self,from:Data(json.utf8))}
        let queued=try status(#"{"status":"queued","queue_position":3,"queue_total":4}"#)
        let moved=try status(#"{"status":"queued","queue_position":2,"queue_total":4}"#)
        let running=try status(#"{"status":"running"}"#)
        var policy=WorkerSavePoll()
        XCTAssertEqual((0...4).map{_ in policy.delay(status:queued)},[2,4,8,10,10])
        XCTAssertEqual(policy.delay(status:moved),2)
        XCTAssertEqual(policy.delay(status:running),2)
    }
}
