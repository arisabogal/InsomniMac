//
//  ClamshellWatchdogClient.swift
//  InsomniMac
//

import Foundation

@MainActor
final class ClamshellWatchdogClient: ClamshellSleepPreventing {
    enum Failure: LocalizedError {
        case helperMissing
        case launchFailed(String)
        case helperRejected(String)

        var errorDescription: String? {
            switch self {
            case .helperMissing:
                "The bundled clamshell watchdog is missing. Reinstall InsomniMac."
            case let .launchFailed(message):
                "The clamshell watchdog could not launch: \(message)"
            case let .helperRejected(message):
                "The clamshell watchdog could not start: \(message)"
            }
        }
    }

    private var process: Process?
    private var controlPipe: Pipe?

    var isRunning: Bool {
        process?.isRunning == true
    }

    func start() throws {
        if isRunning { return }
        stop()

        let executableURL = Bundle.main.url(forAuxiliaryExecutable: "InsomniMacWatchdog")
            ?? Bundle.main.url(forResource: "InsomniMacWatchdog", withExtension: nil)

        guard let executableURL else {
            throw Failure.helperMissing
        }

        let process = Process()
        let controlPipe = Pipe()
        let responsePipe = Pipe()

        process.executableURL = executableURL
        process.standardInput = controlPipe
        process.standardOutput = responsePipe
        process.standardError = responsePipe

        do {
            try process.run()
        } catch {
            throw Failure.launchFailed(error.localizedDescription)
        }

        let responseData = responsePipe.fileHandleForReading.availableData
        let response = String(decoding: responseData, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard response == "ready", process.isRunning else {
            controlPipe.fileHandleForWriting.closeFile()
            if process.isRunning {
                process.terminate()
            }
            throw Failure.helperRejected(response.isEmpty ? "No response from helper." : response)
        }

        self.process = process
        self.controlPipe = controlPipe
    }

    func stop() {
        guard let process else {
            controlPipe = nil
            return
        }

        process.terminationHandler = nil
        controlPipe?.fileHandleForWriting.closeFile()
        process.waitUntilExit()

        self.process = nil
        controlPipe = nil
    }
}
