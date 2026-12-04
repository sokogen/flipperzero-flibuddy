import Foundation
import Testing
@testable import FliBuddyCore

/// A scan of the synthetic Bambu fixture under a new scan id.
private func scan(_ scanId: String) throws -> Scan {
    var scan = try fixtureScan()
    scan.scanId = scanId
    return scan
}

/// The NTAG fixture: another tag than `scan(_:)`, so both stay in the feed.
private func otherScan() throws -> Scan {
    try fixtureScan("scan_ntag")
}

@Suite("Session: removing a row")
struct SessionRemoveTests {
    @Test func removeDropsThatRowOnly() async throws {
        let session = Session(settings: testSettings, inventory: FakeInventory(spools: [knownSpool()]))
        let first = await session.record(try scan("s-1"))
        let second = await session.record(try otherScan())

        #expect(await session.remove(row: first))

        #expect(await session.rows.map(\.id) == [second])
    }

    @Test func removingAGoneRowIsRefused() async throws {
        let session = Session(settings: testSettings, inventory: FakeInventory())
        let id = await session.record(try scan("s-1"))
        await session.clear()

        #expect(await !session.remove(row: id))
    }

    @Test func removeNeverTouchesBambuddy() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let session = Session(settings: testSettings, inventory: inventory)
        _ = await session.handleScan(try fixtureScan())
        let calls = inventory.calls
        let id = try #require(await session.rows.first?.id)

        #expect(await session.remove(row: id))

        #expect(inventory.calls == calls)
        #expect(inventory.spools == [knownSpool()])
    }

    @Test func removeIsPublished() async throws {
        let session = Session(settings: testSettings, inventory: FakeInventory())
        let id = await session.record(try scan("s-1"))
        let snapshots = await Collector.draining(await session.snapshots())
        #expect(await eventually { await snapshots.items.last?.rows.count == 1 })

        await session.remove(row: id)

        #expect(await eventually { await snapshots.items.last?.rows.isEmpty == true })
    }

    @Test func theTagScannedAgainComesBackAsANewRow() async throws {
        let session = Session(settings: testSettings, inventory: FakeInventory(spools: [knownSpool()]))
        let id = await session.record(try scan("s-1"))
        await session.remove(row: id)

        let again = await session.record(try scan("s-2"))

        #expect(again != id)
        #expect(await session.rows.map(\.scanId) == ["s-2"])
    }

    // The row is busy while anything on it waits for Bambuddy: removing it
    // then is refused, so no answer lands on a row the user dropped and no
    // removal races a write.

    @Test func aHostSaveUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let session = Session(settings: testSettings, inventory: inventory)
        _ = await session.handleScan(try fixtureScan())
        let id = try #require(await session.rows.first?.id)
        inventory.updateDelay = .milliseconds(200)

        let save = Task { try await session.saveWeight(row: id, grams: 734, mode: .gross) }
        #expect(await eventually { await session.snapshot.busyRows.contains(id) })
        #expect(await !session.remove(row: id))
        try await save.value

        #expect(await session.rows.first?.status == .saved)
        #expect(await session.snapshot.busyRows.isEmpty)
        #expect(await session.remove(row: id))
    }

    @Test func aFlipperWeighUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let session = Session(settings: testSettings, inventory: inventory)
        _ = await session.handleScan(try fixtureScan())
        let id = try #require(await session.rows.first?.id)
        inventory.updateDelay = .milliseconds(200)

        let weigh = Task { await session.handleIntent(try weighIntent(grams: 734, mode: .gross)) }
        #expect(await eventually { await session.snapshot.busyRows.contains(id) })
        #expect(await !session.remove(row: id))

        #expect(try await weigh.value.ok)
        #expect(await session.rows.map(\.id) == [id])
        #expect(await session.remove(row: id))
    }

    @Test func aLookupUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        inventory.spoolmanDelay = .milliseconds(200)
        let session = Session(settings: testSettings, inventory: inventory)
        let id = await session.record(try fixtureScan())

        let lookup = Task { await session.lookup(row: id) }
        #expect(await eventually { await session.snapshot.busyRows.contains(id) })
        #expect(await !session.remove(row: id))

        #expect(await lookup.value.status == .found)
        #expect(await session.rows.first?.status == .awaitingWeight)
        #expect(await session.remove(row: id))
    }

    @Test func aHostCreateUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory()
        let session = Session(settings: testSettings, inventory: inventory)
        let id = await session.record(try otherScan())
        _ = await session.lookup(row: id)
        inventory.onCreate = { try? await Task.sleep(for: .milliseconds(200)) }
        let tag = try #require(await session.rows.first?.tag)
        let form = NewSpool(
            material: "PETG", colorName: "Jade White", labelWeight: 1000, coreWeight: 250, tagUid: tag.uid,
            tagType: tag.kind.bambuddyTagType
        )

        let create = Task { try await session.createSpool(row: id, form) }
        #expect(await eventually { await session.snapshot.busyRows.contains(id) })
        #expect(await !session.remove(row: id))
        _ = try await create.value

        #expect(await session.remove(row: id))
    }

    @Test func anIdleRowIsNotBusy() async throws {
        let session = Session(settings: testSettings, inventory: FakeInventory(spools: [knownSpool()]))
        _ = await session.handleScan(try fixtureScan())

        #expect(await session.snapshot.busyRows.isEmpty)
    }

    @Test func removeAndARefusalAreLogged() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let session = Session(settings: testSettings, inventory: inventory)
        _ = await session.handleScan(try fixtureScan())
        let id = try #require(await session.rows.first?.id)
        inventory.updateDelay = .milliseconds(200)

        let sink = try await capturingLog {
            let save = Task { try await session.saveWeight(row: id, grams: 734, mode: .gross) }
            #expect(await eventually { await session.snapshot.busyRows.contains(id) })
            await session.remove(row: id)
            try await save.value
            await session.remove(row: id)
        }

        #expect(sink.events("session remove") == [
            "session remove refused: id=s-000012 busy",
            "session remove: id=s-000012",
        ])
    }
}

@MainActor
@Suite("FeedViewModel: removing a row")
struct FeedViewModelRemoveTests {
    private func makeModel(_ inventory: FakeInventory = FakeInventory(spools: [knownSpool()])) -> (FeedViewModel, Session) {
        let session = Session(settings: testSettings, inventory: inventory)
        return (FeedViewModel(session: session, settings: testSettings), session)
    }

    @Test func removeDropsTheRowAndItsDraft() async throws {
        let (model, session) = makeModel()
        let id = await session.record(try scan("s-1"))
        _ = await session.lookup(row: id)
        let other = await session.record(try otherScan())
        model.apply(await session.snapshot)
        model.setWeightText("734", for: id)
        model.setMode(.net, for: id)

        #expect(await model.remove(id))

        #expect(model.items.map(\.id) == [other])
        #expect(model.item(id) == nil)
        #expect(await session.rows.map(\.id) == [other])
        #expect(model.draft(for: id) == FeedViewModel.Draft(value: "", touched: false, mode: testSettings.defaultMode))
    }

    @Test func anIdleRowCanBeRemoved() async throws {
        let (model, session) = makeModel()
        let id = await session.record(try scan("s-1"))
        _ = await session.lookup(row: id)
        model.apply(await session.snapshot)

        #expect(model.canRemove(id))
    }

    @Test func aRowNotInTheFeedCannotBeRemoved() async throws {
        let (model, _) = makeModel()

        #expect(!model.canRemove(UUID()))
        #expect(await !model.remove(UUID()))
    }

    @Test func aSaveUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let (model, session) = makeModel(inventory)
        let id = await session.record(try scan("s-1"))
        _ = await session.lookup(row: id)
        model.apply(await session.snapshot)
        model.setWeightText("734", for: id)
        inventory.updateDelay = .milliseconds(200)

        let save = Task { await model.save(id) }
        #expect(await eventually { model.isBusy(id) })
        #expect(!model.canRemove(id))
        #expect(await !model.remove(id))

        #expect(await save.value)
        #expect(await session.rows.first?.status == .saved)
        #expect(model.canRemove(id))
    }

    @Test func aFlipperWriteUnderWayKeepsTheRow() async throws {
        let inventory = FakeInventory(spools: [knownSpool()])
        let (model, session) = makeModel(inventory)
        let observer = Task { await model.observe() }
        defer { observer.cancel() }
        _ = await session.handleScan(try fixtureScan())
        #expect(await eventually { model.items.count == 1 })
        let id = try #require(model.items.first?.id)
        inventory.updateDelay = .milliseconds(200)

        let weigh = Task { await session.handleIntent(try weighIntent(grams: 734, mode: .gross)) }
        #expect(await eventually { !model.canRemove(id) })
        #expect(await !model.remove(id))

        #expect(try await weigh.value.ok)
        #expect(await eventually { model.canRemove(id) })
        #expect(model.item(id) != nil)
    }

    @Test func removingTheFocusedRowMovesTheFocusOff() async throws {
        let (model, session) = makeModel()
        let id = await session.record(try scan("s-1"))
        _ = await session.lookup(row: id)
        model.apply(await session.snapshot)
        model.focusedRow = id

        #expect(await model.remove(id))

        #expect(model.focusedRow == nil)
        #expect(model.focusedField == nil)
    }
}
