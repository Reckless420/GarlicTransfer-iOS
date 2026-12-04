import Foundation
import XCTest
@testable import GarlicCore

final class PublicUpdateTests:XCTestCase {
    func testPublicReleaseSelection()throws {
        let digest="sha256:"+String(repeating:"a",count:64)
        func release(_ build:Int,_ run:Int,_ draft:Bool=false,_ hash:String?=nil)->[String:Any] {
            ["tag_name":"ios-build-\(run)","draft":draft,"assets":[["id":run,"name":"GarlicTransfer-iOS-prototype-unsigned-v0.4.94-b\(build).ipa","state":"uploaded","digest":hash ?? digest,"size":1024]]]
        }
        let data=try JSONSerialization.data(withJSONObject:[release(104,1),release(105,2),release(106,3,true),release(107,4,false,"invalid")])
        let result=try XCTUnwrap(AppUpdateCheck.latestPublicBuild(data))
        XCTAssertEqual(result.version.build,105)
        XCTAssertEqual(result.runID,2)
        XCTAssertEqual(result.downloadURL.host,"github.com")
        XCTAssertEqual(result.digest,digest)
        XCTAssertNil(try AppUpdateCheck.latestPublicBuild(JSONSerialization.data(withJSONObject:[release(104,1)])))
    }
}
