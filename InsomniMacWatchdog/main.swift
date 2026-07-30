//
//  main.swift
//  InsomniMacWatchdog
//

import Darwin
import Foundation
import IOKit
import IOKit.pwr_mgt

private let clamshellSleepStateMethod = UInt32(kPMSetClamshellSleepState)
private let refreshIntervalMilliseconds: Int32 = 2_000

private func setClamshellSleepDisabled(_ isDisabled: Bool) -> IOReturn {
    let connection = IOPMFindPowerManagement(mach_port_t(MACH_PORT_NULL))
    guard connection != IO_OBJECT_NULL else {
        return kIOReturnNotFound
    }
    defer { IOServiceClose(connection) }

    var input: [UInt64] = [isDisabled ? 1 : 0]
    return input.withUnsafeMutableBufferPointer { buffer in
        IOConnectCallScalarMethod(
            connection,
            clamshellSleepStateMethod,
            buffer.baseAddress,
            1,
            nil,
            nil
        )
    }
}

private func writeResponse(_ response: String) {
    FileHandle.standardOutput.write(Data("\(response)\n".utf8))
}

let initialResult = setClamshellSleepDisabled(true)
guard initialResult == kIOReturnSuccess else {
    writeResponse("IOKit error \(initialResult)")
    exit(EXIT_FAILURE)
}

writeResponse("ready")

var input = pollfd(
    fd: STDIN_FILENO,
    events: Int16(POLLIN | POLLHUP | POLLERR),
    revents: 0
)

while true {
    let pollResult = poll(&input, 1, refreshIntervalMilliseconds)

    if pollResult == 0 {
        _ = setClamshellSleepDisabled(true)
        continue
    }

    if pollResult < 0, errno == EINTR {
        continue
    }

    break
}

let restoreResult = setClamshellSleepDisabled(false)
exit(restoreResult == kIOReturnSuccess ? EXIT_SUCCESS : EXIT_FAILURE)
