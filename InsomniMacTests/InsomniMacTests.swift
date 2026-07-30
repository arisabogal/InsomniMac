//
//  InsomniMacTests.swift
//  InsomniMacTests
//
//  Created by Ari Sabogal on 3/30/26.
//

import Testing
import Foundation
import IOKit
@testable import InsomniMac

struct InsomniMacTests {

    @Test func remoteModeInstructionIsAddedAndRemovedWithoutChangingOtherContent() throws {
        let fileManager = FileManager.default
        let homeDirectory = fileManager.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        let instructionsURL = homeDirectory.appending(path: ".codex/AGENTS.md")
        try fileManager.createDirectory(
            at: instructionsURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try "# Existing instructions\n\nKeep this line.\n".write(
            to: instructionsURL,
            atomically: true,
            encoding: .utf8
        )
        defer { try? fileManager.removeItem(at: homeDirectory) }

        let manager = RemoteModeInstructionsManager(homeDirectory: homeDirectory)
        try manager.setRemoteModeActive(true)
        try manager.setRemoteModeActive(true)

        let activeText = try String(contentsOf: instructionsURL, encoding: .utf8)
        #expect(activeText.components(separatedBy: RemoteModeInstructionsManager.instructionLine).count == 2)
        #expect(activeText.contains("Keep this line."))

        try manager.setRemoteModeActive(false)

        let inactiveText = try String(contentsOf: instructionsURL, encoding: .utf8)
        #expect(inactiveText == "# Existing instructions\n\nKeep this line.\n")
    }

    @Test @MainActor
    func failedAssertionCreationRollsBackEveryProtection() {
        let powerDriver = FakePowerAssertionDriver()
        powerDriver.createResults = [kIOReturnSuccess, kIOReturnError]
        let watchdog = FakeClamshellWatchdog()
        let controller = SleepAssertionController(
            powerDriver: powerDriver,
            clamshellWatchdog: watchdog
        )

        var didThrow = false
        do {
            try controller.activate(preventLidClosedSleep: true)
        } catch {
            didThrow = true
        }

        #expect(didThrow)
        #expect(powerDriver.beginActivityCount == 1)
        #expect(powerDriver.endActivityCount == 1)
        #expect(powerDriver.releasedAssertionIDs == [1])
        #expect(!watchdog.isRunning)
    }

    @Test @MainActor
    func verificationRecreatesAnAssertionThatWasLost() throws {
        let powerDriver = FakePowerAssertionDriver()
        let watchdog = FakeClamshellWatchdog()
        let controller = SleepAssertionController(
            powerDriver: powerDriver,
            clamshellWatchdog: watchdog
        )

        try controller.activate(preventLidClosedSleep: false)
        powerDriver.refreshResults[1] = kIOReturnNotFound

        try controller.verifyAndRepair()

        #expect(powerDriver.releasedAssertionIDs == [1])
        #expect(powerDriver.createdAssertionIDs == [1, 2, 3])
        controller.deactivate()
    }

    @Test @MainActor
    func verificationRestartsAStoppedClamshellWatchdog() throws {
        let powerDriver = FakePowerAssertionDriver()
        let watchdog = FakeClamshellWatchdog()
        let controller = SleepAssertionController(
            powerDriver: powerDriver,
            clamshellWatchdog: watchdog
        )

        try controller.activate(preventLidClosedSleep: true)
        watchdog.isRunning = false

        try controller.verifyAndRepair()

        #expect(watchdog.startCount == 2)
        #expect(watchdog.isRunning)
        controller.deactivate()
        #expect(watchdog.stopCount == 1)
    }

}

@MainActor
private final class FakePowerAssertionDriver: PowerAssertionDriving {
    var createResults: [IOReturn] = []
    var refreshResults: [IOPMAssertionID: IOReturn] = [:]
    private(set) var beginActivityCount = 0
    private(set) var endActivityCount = 0
    private(set) var createdAssertionIDs: [IOPMAssertionID] = []
    private(set) var releasedAssertionIDs: [IOPMAssertionID] = []

    func beginActivity() -> NSObjectProtocol {
        beginActivityCount += 1
        return NSObject()
    }

    func endActivity(_ token: NSObjectProtocol) {
        endActivityCount += 1
    }

    func createAssertion(
        type: CFString,
        name: String,
        id: inout IOPMAssertionID
    ) -> IOReturn {
        let result = createResults.isEmpty ? kIOReturnSuccess : createResults.removeFirst()
        guard result == kIOReturnSuccess else { return result }

        id = IOPMAssertionID(createdAssertionIDs.count + 1)
        createdAssertionIDs.append(id)
        return result
    }

    func refreshAssertion(_ id: IOPMAssertionID) -> IOReturn {
        refreshResults[id] ?? kIOReturnSuccess
    }

    func releaseAssertion(_ id: IOPMAssertionID) -> IOReturn {
        releasedAssertionIDs.append(id)
        return kIOReturnSuccess
    }
}

@MainActor
private final class FakeClamshellWatchdog: ClamshellSleepPreventing {
    var isRunning = false
    private(set) var startCount = 0
    private(set) var stopCount = 0

    func start() throws {
        startCount += 1
        isRunning = true
    }

    func stop() {
        guard isRunning else { return }
        stopCount += 1
        isRunning = false
    }
}
