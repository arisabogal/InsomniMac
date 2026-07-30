//
//  SleepAssertionController.swift
//  InsomniMac
//
//  Created by Codex on 3/30/26.
//

import Foundation
import IOKit
import IOKit.pwr_mgt

@MainActor
protocol PowerAssertionDriving: AnyObject {
    func beginActivity() -> NSObjectProtocol
    func endActivity(_ token: NSObjectProtocol)
    func createAssertion(type: CFString, name: String, id: inout IOPMAssertionID) -> IOReturn
    func refreshAssertion(_ id: IOPMAssertionID) -> IOReturn
    func releaseAssertion(_ id: IOPMAssertionID) -> IOReturn
}

@MainActor
final class SystemPowerAssertionDriver: PowerAssertionDriving {
    func beginActivity() -> NSObjectProtocol {
        ProcessInfo.processInfo.beginActivity(
            options: [.idleSystemSleepDisabled, .idleDisplaySleepDisabled],
            reason: "Awake Lock is active"
        )
    }

    func endActivity(_ token: NSObjectProtocol) {
        ProcessInfo.processInfo.endActivity(token)
    }

    func createAssertion(
        type: CFString,
        name: String,
        id: inout IOPMAssertionID
    ) -> IOReturn {
        IOPMAssertionCreateWithName(
            type,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            name as CFString,
            &id
        )
    }

    func refreshAssertion(_ id: IOPMAssertionID) -> IOReturn {
        let level = NSNumber(value: kIOPMAssertionLevelOn)
        return IOPMAssertionSetProperty(id, kIOPMAssertionLevelKey as CFString, level)
    }

    func releaseAssertion(_ id: IOPMAssertionID) -> IOReturn {
        IOPMAssertionRelease(id)
    }
}

@MainActor
protocol ClamshellSleepPreventing: AnyObject {
    var isRunning: Bool { get }
    func start() throws
    func stop()
}

@MainActor
final class SleepAssertionController {
    enum Failure: LocalizedError {
        case assertionCreation(name: String, code: IOReturn)
        case assertionRepair(name: String, code: IOReturn)
        case clamshellWatchdog(String)

        var errorDescription: String? {
            switch self {
            case let .assertionCreation(name, code):
                "Could not create the \(name) power assertion (IOKit error \(code))."
            case let .assertionRepair(name, code):
                "Could not repair the \(name) power assertion (IOKit error \(code))."
            case let .clamshellWatchdog(message):
                "Could not protect against lid-close sleep: \(message)"
            }
        }
    }

    private struct Assertion {
        let type: CFString
        let name: String
        var id: IOPMAssertionID = 0
    }

    private let powerDriver: any PowerAssertionDriving
    private let clamshellWatchdog: any ClamshellSleepPreventing

    private var activityToken: NSObjectProtocol?
    private var systemAssertion = Assertion(
        type: kIOPMAssertPreventUserIdleSystemSleep as CFString,
        name: "InsomniMac System Sleep Lock"
    )
    private var displayAssertion = Assertion(
        type: kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
        name: "InsomniMac Display Sleep Lock"
    )
    private var preventsLidClosedSleep = false

    init() {
        self.powerDriver = SystemPowerAssertionDriver()
        self.clamshellWatchdog = ClamshellWatchdogClient()
    }

    init(
        powerDriver: any PowerAssertionDriving,
        clamshellWatchdog: any ClamshellSleepPreventing
    ) {
        self.powerDriver = powerDriver
        self.clamshellWatchdog = clamshellWatchdog
    }

    func activate(preventLidClosedSleep: Bool) throws {
        guard activityToken == nil else { return }

        activityToken = powerDriver.beginActivity()

        do {
            try createAssertion(&systemAssertion)
            try createAssertion(&displayAssertion)

            if preventLidClosedSleep {
                try startClamshellWatchdog()
            }

            preventsLidClosedSleep = preventLidClosedSleep
        } catch {
            deactivate()
            throw error
        }
    }

    func deactivate() {
        preventsLidClosedSleep = false
        clamshellWatchdog.stop()

        if let activityToken {
            powerDriver.endActivity(activityToken)
            self.activityToken = nil
        }

        releaseAssertion(&systemAssertion)
        releaseAssertion(&displayAssertion)
    }

    func updateLidClosedSleepPrevention(_ isEnabled: Bool) throws {
        guard activityToken != nil else { return }

        if isEnabled {
            try startClamshellWatchdog()
        } else {
            clamshellWatchdog.stop()
        }

        preventsLidClosedSleep = isEnabled
    }

    func verifyAndRepair() throws {
        guard activityToken != nil else { return }

        try refreshOrRecreateAssertion(&systemAssertion)
        try refreshOrRecreateAssertion(&displayAssertion)

        if preventsLidClosedSleep, !clamshellWatchdog.isRunning {
            try startClamshellWatchdog()
        }
    }

    private func createAssertion(_ assertion: inout Assertion) throws {
        guard assertion.id == 0 else { return }

        let result = powerDriver.createAssertion(
            type: assertion.type,
            name: assertion.name,
            id: &assertion.id
        )

        guard result == kIOReturnSuccess else {
            assertion.id = 0
            throw Failure.assertionCreation(name: assertion.name, code: result)
        }
    }

    private func refreshOrRecreateAssertion(_ assertion: inout Assertion) throws {
        if assertion.id != 0,
           powerDriver.refreshAssertion(assertion.id) == kIOReturnSuccess {
            return
        }

        releaseAssertion(&assertion)

        let result = powerDriver.createAssertion(
            type: assertion.type,
            name: assertion.name,
            id: &assertion.id
        )

        guard result == kIOReturnSuccess else {
            assertion.id = 0
            throw Failure.assertionRepair(name: assertion.name, code: result)
        }
    }

    private func releaseAssertion(_ assertion: inout Assertion) {
        guard assertion.id != 0 else { return }
        _ = powerDriver.releaseAssertion(assertion.id)
        assertion.id = 0
    }

    private func startClamshellWatchdog() throws {
        do {
            try clamshellWatchdog.start()
        } catch {
            throw Failure.clamshellWatchdog(error.localizedDescription)
        }
    }
}
