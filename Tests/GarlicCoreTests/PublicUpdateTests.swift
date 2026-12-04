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
    func testVersionOnlyIPAWithBuildInTag()throws {
        let digest="sha256:"+String(repeating:"b",count:64)
        func release(_ tag:String,_ name:String)->[String:Any] {
            ["tag_name":tag,"draft":false,"assets":[["id":1,"name":name,"state":"uploaded","digest":digest,"size":1024]]]
        }
        let data=try JSONSerialization.data(withJSONObject:[
            release("ios-build-1","GarlicTransfer-iOS-prototype-unsigned-v0.4.96-b107.ipa"),
            release("ios-build-2-b108","GarlicTransfer-iOS-0.4.97.ipa"),
            release("ios-build-3-b109","GarlicTransfer-iOS-0.4.97.ipa"),
            release("ios-build-4","GarlicTransfer-iOS-9.9.9.ipa"),
            release("ios-build-5-b110","GarlicTransfer-iOS-09.9.9.ipa"),
            release("ios-build-6-b0109","GarlicTransfer-iOS-9.9.9.ipa"),
            release("ios-build-7-b110","GarlicTransfer-iOS-9.9.9.ipa.sha256")
        ])
        let result=try XCTUnwrap(AppUpdateCheck.latestPublicBuild(data))
        XCTAssertEqual(result.version,AppBuildVersion(version:"0.4.97",build:109))
        XCTAssertEqual(result.assetName,"GarlicTransfer-iOS-0.4.97.ipa")
        XCTAssertEqual(result.tag,"ios-build-3-b109")
        XCTAssertEqual(result.downloadURL.path,"/jxz4y/GarlicTransfer-iOS/releases/download/ios-build-3-b109/GarlicTransfer-iOS-0.4.97.ipa")
    }
}
