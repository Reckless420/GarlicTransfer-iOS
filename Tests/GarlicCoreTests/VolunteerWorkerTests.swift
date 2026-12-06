import Foundation
import XCTest
@testable import GarlicCore

final class VolunteerWorkerTests:XCTestCase {
    func testPinnedPayloadIdentity() {
        XCTAssertTrue(VolunteerWorkerRelease.matchesPayload(size:231144,digest:VolunteerWorkerRelease.sha256,hasELFMagic:true))
        XCTAssertFalse(VolunteerWorkerRelease.matchesPayload(size:231143,digest:VolunteerWorkerRelease.sha256,hasELFMagic:true))
        XCTAssertFalse(VolunteerWorkerRelease.matchesPayload(size:231144,digest:"bad",hasELFMagic:true))
        XCTAssertFalse(VolunteerWorkerRelease.matchesPayload(size:231144,digest:VolunteerWorkerRelease.sha256,hasELFMagic:false))
        XCTAssertEqual(VolunteerWorkerRelease.url.host,"github.com")
        XCTAssertEqual(VolunteerWorkerRelease.loaderPort,9021)
        XCTAssertEqual(VolunteerWorkerRelease.killPort,8088)
    }
    func testVolunteerConfigurationDefaultsAndBounds() {
        let config=VolunteerWorkerConfig()
        XCTAssertEqual(config.settingsText,"serverHost=garlicsaves.com\nserverPort=80\nconnectionMode=http\npollInterval=60\nhttpConcurrentWorkers=1\nkillPort=8088\n")
        let bounded=VolunteerWorkerConfig(pollInterval:0,httpWorkers:99)
        XCTAssertEqual(bounded.pollInterval,60)
        XCTAssertEqual(bounded.httpWorkers,8)
        XCTAssertEqual(VolunteerWorkerConfig(pollInterval:999,httpWorkers:0).pollInterval,600)
        XCTAssertEqual(VolunteerWorkerConfig(pollInterval:999,httpWorkers:0).httpWorkers,1)
        XCTAssertFalse(config.settingsText.contains("workerKey"))
    }
    func testReceiptPreventsCrossConsoleStop()throws {
        var receipt=VolunteerWorkerReceipt(ip:"192.168.1.10",hostID:"ABCDEF")
        XCTAssertTrue(receipt.conflicts(ip:"192.168.1.10",hostID:"other"))
        XCTAssertTrue(receipt.conflicts(ip:"192.168.1.12",hostID:"abcdef"))
        XCTAssertFalse(receipt.conflicts(ip:"192.168.1.12",hostID:"other"))
        XCTAssertFalse(receipt.allowsEmergencyStop(ip:"192.168.1.10",hostID:"abcdef"))
        receipt.delivered=true
        XCTAssertTrue(receipt.allowsEmergencyStop(ip:"192.168.1.10",hostID:"ABCDEF"))
        XCTAssertFalse(receipt.allowsEmergencyStop(ip:"192.168.1.12",hostID:"abcdef"))
        XCTAssertFalse(receipt.allowsEmergencyStop(ip:"192.168.1.10",hostID:"other"))
        XCTAssertEqual(try JSONDecoder().decode(VolunteerWorkerReceipt.self,from:JSONEncoder().encode(receipt)),receipt)
    }
}
