import Foundation
import XCTest
@testable import GarlicCore

final class BatchDecryptTests:XCTestCase {
    func testGroupingAndLimit() {
        let ids=(0..<24).map{_ in UUID()}
        let inputs=ids.enumerated().map{index,id in BatchDecryptPolicy.Input(id:id,group:index==1 ? "other" : "game",name:"sdimg_\(index)",size:1024*1024)}
        let result=BatchDecryptPolicy.select(inputs,starting:ids[0])
        XCTAssertEqual(result.count,20)
        XCTAssertEqual(result,Array(ids.filter{$0 != ids[1]}.prefix(20)))
        XCTAssertFalse(result.contains(ids[1]))
    }
    func testSizeAndCollision() {
        let a=UUID(),b=UUID(),c=UUID()
        let inputs:[BatchDecryptPolicy.Input]=[
            .init(id:a,group:"game",name:"sdimg_a",size:80*1024*1024),
            .init(id:b,group:"game",name:"sdimg_a",size:1024*1024),
            .init(id:c,group:"game",name:"sdimg_b",size:80*1024*1024)]
        XCTAssertEqual(BatchDecryptPolicy.select(inputs,starting:a),[a])
    }
    func testCompleteResultRequired()throws {
        try BatchDecryptPolicy.validateReturnedNames(expected:["sdimg_a","sdimg_b"],actual:["sdimg_b","sdimg_a"])
        XCTAssertThrowsError(try BatchDecryptPolicy.validateReturnedNames(expected:["sdimg_a","sdimg_b"],actual:["sdimg_a"]))
        XCTAssertThrowsError(try BatchDecryptPolicy.validateReturnedNames(expected:["sdimg_a","sdimg_b"],actual:["sdimg_a","sdimg_c"]))
    }
}
