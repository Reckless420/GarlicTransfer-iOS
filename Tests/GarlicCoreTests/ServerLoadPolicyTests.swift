import Foundation
import XCTest
@testable import GarlicCore

final class ServerLoadPolicyTests:XCTestCase {
    func testOraclePreflightUsesOnlyFreshAggregateLoad() {
        let now=Date(timeIntervalSince1970:10000)
        func decision(_ queued:Int,_ workers:Int=10,_ age:TimeInterval=0)->TransferOraclePreflight.Decision {
            TransferOraclePreflight.decision(queued:queued,workers:workers,timestamp:now.addingTimeInterval(-age),now:now)
        }
        XCTAssertEqual(decision(0),.ready)
        XCTAssertEqual(decision(99),.ready)
        XCTAssertEqual(decision(100),.warn)
        XCTAssertEqual(decision(299),.warn)
        XCTAssertEqual(decision(300),.deferTransfer)
        XCTAssertEqual(decision(1131),.deferTransfer)
        XCTAssertEqual(decision(0,0),.deferTransfer)
        XCTAssertEqual(decision(1131,10,61),.unknown)
        XCTAssertEqual(decision(1131,10,-6),.unknown)
        XCTAssertEqual(decision(-1),.unknown)
        XCTAssertEqual(decision(10,-1),.unknown)
    }
    func testCongestionAndRecovery() {
        XCTAssertFalse(ServerLoadPolicy.congested(queued:11,workers:110,previouslyCongested:false))
        XCTAssertTrue(ServerLoadPolicy.congested(queued:50,workers:100,previouslyCongested:false))
        XCTAssertTrue(ServerLoadPolicy.congested(queued:26,workers:100,previouslyCongested:true))
        XCTAssertFalse(ServerLoadPolicy.congested(queued:25,workers:100,previouslyCongested:true))
        XCTAssertTrue(ServerLoadPolicy.congested(queued:0,workers:0,previouslyCongested:false))
    }
    func testPriorityAndUnavailableStats() {
        XCTAssertFalse(ServerLoadPolicy.allowsFast(priority:false,congested:true,statsAvailable:true))
        XCTAssertFalse(ServerLoadPolicy.allowsFast(priority:false,congested:false,statsAvailable:false))
        XCTAssertTrue(ServerLoadPolicy.allowsFast(priority:true,congested:true,statsAvailable:false))
        XCTAssertFalse(ServerLoadPolicy.allowsFast(priority:false,congested:false,statsAvailable:true))
        XCTAssertTrue(ServerLoadPolicy.allowsFast(priority:false,congested:true,statsAvailable:true,developerOverride:true))
        XCTAssertTrue(ServerLoadPolicy.allowsFast(priority:false,congested:true,statsAvailable:false,developerOverride:true))
        XCTAssertFalse(ServerLoadPolicy.allowsFast(priority:false,congested:true,statsAvailable:true,developerOverride:false))
    }
    func testFreshnessAndDrainingExistingJobs() {
        let now=Date(timeIntervalSince1970:10000)
        XCTAssertTrue(ServerLoadPolicy.fresh(timestamp:now.addingTimeInterval(-300),now:now))
        XCTAssertFalse(ServerLoadPolicy.fresh(timestamp:now.addingTimeInterval(-601),now:now))
        XCTAssertNil(QueueWindow.next(known:[1,2],pending:[3],active:Set([1,2]),submitting:nil,limit:1))
        XCTAssertNil(QueueWindow.next(known:[2],pending:[3],active:Set([2]),submitting:nil,limit:1))
        XCTAssertEqual(QueueWindow.next(known:[],pending:[3],active:Set<Int>(),submitting:nil,limit:1),3)
    }
}
