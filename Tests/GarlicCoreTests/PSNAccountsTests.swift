import XCTest
@testable import GarlicCore

final class PSNAccountsTests: XCTestCase {
    func testDownloadProfileWritePolicy() {
        func allowed(_ phase:String,busy:Bool=true,downloading:Bool=true,adding:Bool=true,permitted:Bool=true,available:Bool=true)->Bool {
            PSNAccountWritePolicy.allowsSave(accountsAvailable:available,busy:busy,downloading:downloading,phase:phase,adding:adding,allowDownloadSession:permitted)
        }
        XCTAssertTrue(allowed("select"))
        XCTAssertTrue(allowed("finish"))
        XCTAssertFalse(allowed("receiving"))
        XCTAssertFalse(allowed("closing"))
        XCTAssertFalse(allowed("select",adding:false))
        XCTAssertFalse(allowed("select",permitted:false))
        XCTAssertFalse(allowed("select",downloading:false))
        XCTAssertFalse(allowed("select",available:false))
        XCTAssertTrue(allowed("idle",busy:false,downloading:false,adding:false,permitted:false))
        XCTAssertFalse(allowed("idle",busy:false,available:false))
    }
    func testSaveSelectAndRoundtrip() throws {
        var store = PSNAccounts()
        try store.save(name:"  Main  ",accountID:" ABCDEF0123456789 ")
        let id = try XCTUnwrap(store.accounts.first?.id)
        try store.select(id)
        XCTAssertEqual(try store.target(manual:""),"abcdef0123456789")
        XCTAssertEqual(store.accounts.first?.name,"Main")
        XCTAssertEqual(try JSONDecoder().decode(PSNAccounts.self,from:JSONEncoder().encode(store)),store)
    }
    func testDefaultAccountSelectionAndFallback() throws {
        var store=PSNAccounts()
        try store.save(name:"First",accountID:"0123456789abcdef")
        let first=try XCTUnwrap(store.accounts.first?.id)
        XCTAssertEqual(store.defaultID,first)
        XCTAssertEqual(store.selectedID,first)
        try store.save(name:"Second",accountID:"1111111111111111")
        let second=try XCTUnwrap(store.accounts.last?.id)
        try store.setDefault(second)
        try store.select(nil)
        XCTAssertEqual(store.defaultID,second)
        store.selectDefault()
        XCTAssertEqual(store.selectedID,second)
        let restored=try JSONDecoder().decode(PSNAccounts.self,from:JSONEncoder().encode(store))
        XCTAssertEqual(restored.defaultID,second)
        store.remove(second)
        XCTAssertEqual(store.defaultID,first)
        XCTAssertEqual(store.selectedID,first)
    }
    func testStrictRegionTitleMatching() {
        let index=GameTitleIndex(tsv:"PPSA00001\tGame A\nPPSA00002\tGame A\nPPSA00003\tGame B")
        XCTAssertTrue(DestinationTitles.isRelatedDestination("PPSA00002",source:"PPSA00001",index:index))
        XCTAssertFalse(DestinationTitles.isRelatedDestination("PPSA00001",source:"PPSA00001",index:index))
        XCTAssertFalse(DestinationTitles.isRelatedDestination("PPSA00003",source:"PPSA00001",index:index))
        XCTAssertFalse(DestinationTitles.isRelatedDestination("PPSA99999",source:"PPSA00001",index:index))
    }
    func testManualAndExactBytes() throws {
        var store = PSNAccounts()
        try store.save(name:"Main",accountID:"0123456789abcdef")
        try store.select(nil)
        XCTAssertEqual(try store.target(manual:" EFCDAB8967452301 "),"efcdab8967452301")
        XCTAssertThrowsError(try store.target(manual:"bad"))
    }
    func testDuplicateAndInvalid() throws {
        var store = PSNAccounts()
        try store.save(name:"Main",accountID:"0123456789abcdef")
        let before = store
        XCTAssertThrowsError(try store.save(name:"main",accountID:"1111111111111111"))
        XCTAssertThrowsError(try store.save(name:"Other",accountID:"0123456789ABCDEF"))
        XCTAssertThrowsError(try store.save(name:"",accountID:"bad"))
        XCTAssertEqual(store,before)
    }
    func testEditAndRemoveSelection() throws {
        var store = PSNAccounts()
        try store.save(name:"First",accountID:"0123456789abcdef")
        let id = try XCTUnwrap(store.accounts.first?.id)
        try store.select(id)
        try store.save(id:id,name:"Renamed",accountID:"1111111111111111")
        XCTAssertEqual(store.selected?.name,"Renamed")
        XCTAssertEqual(try store.target(manual:""),"1111111111111111")
        store.remove(id)
        XCTAssertNil(store.selectedID)
        XCTAssertThrowsError(try store.target(manual:""))
    }
}

final class ConsoleAccountIdentityTests:XCTestCase {
    func testLocalUserIDFormats() {
        XCTAssertEqual(ConsoleAccountIdentity.localUserID("287454020"),"11223344")
        XCTAssertEqual(ConsoleAccountIdentity.localUserID("-1"),"ffffffff")
        XCTAssertEqual(ConsoleAccountIdentity.localUserID("4294967295"),"ffffffff")
        XCTAssertEqual(ConsoleAccountIdentity.localUserID("0x11223344"),"11223344")
        XCTAssertEqual(ConsoleAccountIdentity.localUserID("abcdef01"),"abcdef01")
        XCTAssertNil(ConsoleAccountIdentity.localUserID("invalid"))
        XCTAssertNil(ConsoleAccountIdentity.localUserID("4294967296"))
    }
    func testWorkerByteOrder() {
        XCTAssertEqual(ConsoleAccountIdentity.canonical(uuid:"0102030405060708",numeric:nil),"0102030405060708")
        XCTAssertEqual(ConsoleAccountIdentity.workerID(uuid:"0102030405060708",numeric:nil),"0807060504030201")
        XCTAssertEqual(ConsoleAccountIdentity.workerID(uuid:nil,numeric:"72623859790382856"),"0807060504030201")
        XCTAssertEqual(ConsoleAccountIdentity.workerID(uuid:nil,numeric:"-1"),"ffffffffffffffff")
        XCTAssertEqual(ConsoleAccountIdentity.workerID(uuid:"0000000000000000",numeric:"1"),"0100000000000000")
        XCTAssertNil(ConsoleAccountIdentity.workerID(uuid:"0000000000000000",numeric:"0"))
        XCTAssertNil(ConsoleAccountIdentity.workerID(uuid:"invalid",numeric:nil))
    }
}
