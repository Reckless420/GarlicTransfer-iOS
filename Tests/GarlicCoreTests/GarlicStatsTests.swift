import XCTest
@testable import GarlicCore

final class GarlicStatsTests:XCTestCase {
    func testPublicSnapshot()throws {
        let html="""
        <h1>GarlicSaves stats</h1>
        <div><b>6</b><span>Queued</span></div>
        <div>124 Workers online</div><div>56,789 Users</div><div>83 Online now</div>
        <div>1723.1 Users / day</div><div>163270 Last 7 days</div>
        <div>66.2 Saves / min</div><div>97%Success rate</div><div>940325 Total jobs</div>
        <script>999 Queued</script>
        <table><tr><td>decrypt</td><td>192,064</td><td>7629</td><td>203534</td><td>96%</td></tr></table>
        """
        let result=try GarlicStatsSnapshot.parse(html)
        XCTAssertEqual(result.value(.queued),"6")
        XCTAssertEqual(result.value(.users),"56,789")
        XCTAssertEqual(result.value(.daily),"1723.1")
        XCTAssertEqual(result.value(.success),"97%")
        XCTAssertEqual(result.operations.first?.total,203534)
        XCTAssertThrowsError(try GarlicStatsSnapshot.parse("<html>Login</html>"))
    }
}
