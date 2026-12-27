import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
import XCTest
@testable import GarlicCore
final class OnlineNetworkSettingsTests:XCTestCase {
    func testOrigins()throws {
        XCTAssertEqual(try OnlineNetworkSettings.origin(" HTTPS://GarlicSaves.com:443/ "),OnlineNetworkSettings.defaultOrigin)
        XCTAssertThrowsError(try OnlineNetworkSettings.origin("http://garlicsaves.com"))
        XCTAssertThrowsError(try OnlineNetworkSettings.origin("https://example.com/path"))
        XCTAssertThrowsError(try OnlineNetworkSettings.origin("https://user@example.com"))
        XCTAssertFalse(OnlineNetworkSettings.sameOrigin(URL(string:"https://example.com:8443")!,URL(string:"https://example.com")!))
    }
    func testCustomHostedServerOrigin()throws {
        let custom=try OnlineNetworkSettings.origin(" https://saves.example.org/ ")
        XCTAssertEqual(custom.absoluteString,"https://saves.example.org")
        XCTAssertFalse(OnlineNetworkSettings.sameOrigin(custom,OnlineNetworkSettings.defaultOrigin))
        XCTAssertTrue(OnlineNetworkSettings.sameOrigin(custom,custom.appendingPathComponent("api/v1/jobs")))
        XCTAssertThrowsError(try OnlineNetworkSettings.origin("https://saves.example.org/register"))
        XCTAssertThrowsError(try OnlineNetworkSettings.origin("https://saves.example.org/?code=example"))
    }
    func testProxy()throws {
        XCTAssertNil(try OnlineNetworkSettings.proxy(""))
        XCTAssertEqual(try OnlineNetworkSettings.proxy("socks5://192.168.0.2:7890")?.port,7890)
        XCTAssertEqual(try OnlineNetworkSettings.proxy("https://proxy.example.com:443")?.scheme,"https")
        XCTAssertThrowsError(try OnlineNetworkSettings.proxy("http://user:pass@proxy.example.com:80"))
        XCTAssertThrowsError(try OnlineNetworkSettings.proxy("http://proxy.example.com"))
        XCTAssertThrowsError(try OnlineNetworkSettings.proxy("ftp://proxy.example.com:21"))
    }
    // iOS 15 proxy path: classic connectionProxyDictionary string keys.
    func testApplyProxyUsesConnectionProxyDictionary()throws {
        let socks=URLSessionConfiguration.ephemeral
        OnlineNetworkSettings.apply(try OnlineNetworkSettings.proxy("socks5://192.168.0.2:7890"),to:socks)
        XCTAssertEqual(socks.connectionProxyDictionary?["SOCKSEnable"] as? Int,1)
        XCTAssertEqual(socks.connectionProxyDictionary?["SOCKSProxy"] as? String,"192.168.0.2")
        XCTAssertEqual(socks.connectionProxyDictionary?["SOCKSPort"] as? Int,7890)
        XCTAssertNil(socks.connectionProxyDictionary?["HTTPEnable"])
        let https=URLSessionConfiguration.ephemeral
        OnlineNetworkSettings.apply(try OnlineNetworkSettings.proxy("https://proxy.example.com:8443"),to:https)
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPEnable"] as? Int,1)
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPProxy"] as? String,"proxy.example.com")
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPPort"] as? Int,8443)
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPSEnable"] as? Int,1)
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPSProxy"] as? String,"proxy.example.com")
        XCTAssertEqual(https.connectionProxyDictionary?["HTTPSPort"] as? Int,8443)
        let http=URLSessionConfiguration.ephemeral
        OnlineNetworkSettings.apply(try OnlineNetworkSettings.proxy("http://proxy.example.com:8080"),to:http)
        XCTAssertEqual(http.connectionProxyDictionary?["HTTPPort"] as? Int,8080)
        XCTAssertNil(http.connectionProxyDictionary?["HTTPSEnable"])
        let none=URLSessionConfiguration.ephemeral
        OnlineNetworkSettings.apply(nil,to:none)
        XCTAssertNil(none.connectionProxyDictionary)
    }
}
