//
//  AwakeLockController.swift
//  InsomniMac
//
//  Created by Codex on 3/30/26.
//

import AppKit
import Combine
import IOKit
import ServiceManagement

@MainActor
final class AwakeLockController: ObservableObject {
    @Published private(set) var isActive = false
    @Published private(set) var isProtectionVerified = false
    @Published private(set) var opensAtLogin = false
    @Published private(set) var showOverlayWhenActive = true
    @Published private(set) var preventsLidClosedSleep = false
    @Published private(set) var sharesRemoteModeWithAgents = true
    @Published private(set) var lastStatusMessage: String?
    @Published private(set) var launchAtLoginStatusMessage: String?
    @Published private(set) var currentHotKey: HotKey

    var hotKeyDisplay: String {
        currentHotKey.displayString
    }

    var statusTitle: String {
        guard isActive else { return "Awake Lock Inactive" }
        return isProtectionVerified ? "Awake Lock Verified" : "Awake Lock Needs Attention"
    }

    var statusSystemImage: String {
        guard isActive else { return "lock.open.fill" }
        return isProtectionVerified ? "lock.shield.fill" : "exclamationmark.triangle.fill"
    }

    private let hotKeyMonitor: GlobalHotKeyMonitor
    private let sleepAssertionController = SleepAssertionController()
    private let remoteModeInstructionsManager = RemoteModeInstructionsManager()
    private lazy var overlayCoordinator = OverlayWindowCoordinator(
        hotKey: currentHotKey,
        onEscape: { [weak self] in
            self?.deactivate()
        },
        onUnexpectedClose: { [weak self] in
            self?.handleUnexpectedOverlayClose()
        }
    )

    private var screenObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var terminationObserver: NSObjectProtocol?
    private var verificationTask: Task<Void, Never>?
    private var onboardingWindowController: OnboardingWindowController?

    init() {
        let storedHotKey = HotKey.loadSaved() ?? .defaultAwakeLock
        self.currentHotKey = storedHotKey
        self.hotKeyMonitor = GlobalHotKeyMonitor(hotKey: storedHotKey)

        hotKeyMonitor.onHotKeyPressed = { [weak self] in
            DispatchQueue.main.async {
                self?.toggle()
            }
        }

        if !hotKeyMonitor.register() {
            lastStatusMessage = "Global shortcut unavailable. Use the menu bar to toggle Awake Lock."
        }

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleScreenConfigurationChange()
            }
        }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.verifyProtectionNow()
            }
        }

        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.shutdownForTermination()
            }
        }

        configureOverlayPreference()
        configureRemoteModePreference()
        configureLaunchAtLogin()
        removeRemoteModeInstructions()
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
        if let terminationObserver {
            NotificationCenter.default.removeObserver(terminationObserver)
        }
        verificationTask?.cancel()
    }

    func toggle() {
        isActive ? deactivate() : activate()
    }

    func activate() {
        guard !isActive else { return }

        lastStatusMessage = nil
        isProtectionVerified = false
        NSApp.activate(ignoringOtherApps: true)
        if showOverlayWhenActive {
            overlayCoordinator.activate()
        }

        do {
            try sleepAssertionController.activate(
                preventLidClosedSleep: preventsLidClosedSleep
            )
        } catch {
            overlayCoordinator.deactivate()
            sleepAssertionController.deactivate()
            lastStatusMessage = "Awake Lock could not start. \(error.localizedDescription)"
            return
        }

        isActive = true
        isProtectionVerified = true
        startVerificationLoop()
        synchronizeRemoteModeInstructions()
    }

    func deactivate() {
        guard isActive else { return }

        verificationTask?.cancel()
        verificationTask = nil
        overlayCoordinator.deactivate()
        sleepAssertionController.deactivate()
        isProtectionVerified = false
        isActive = false
        removeRemoteModeInstructions()
    }

    func quit() {
        deactivate()
        NSApp.terminate(nil)
    }

    func setOpensAtLogin(_ shouldOpenAtLogin: Bool) {
        UserDefaults.standard.set(shouldOpenAtLogin, forKey: Self.opensAtLoginPreferenceKey)
        applyLaunchAtLoginPreference(shouldOpenAtLogin, reportsSuccess: true)
    }

    func setShowOverlayWhenActive(_ shouldShowOverlay: Bool) {
        UserDefaults.standard.set(shouldShowOverlay, forKey: Self.showOverlayPreferenceKey)
        showOverlayWhenActive = shouldShowOverlay

        guard isActive else { return }

        if shouldShowOverlay {
            overlayCoordinator.activate()
        } else {
            overlayCoordinator.deactivate()
        }
    }

    func setPreventsLidClosedSleep(_ shouldPreventSleep: Bool) {
        guard isActive else {
            UserDefaults.standard.set(
                shouldPreventSleep,
                forKey: Self.preventLidClosedSleepPreferenceKey
            )
            preventsLidClosedSleep = shouldPreventSleep
            lastStatusMessage = nil
            return
        }

        do {
            try sleepAssertionController.updateLidClosedSleepPrevention(shouldPreventSleep)
            UserDefaults.standard.set(
                shouldPreventSleep,
                forKey: Self.preventLidClosedSleepPreferenceKey
            )
            preventsLidClosedSleep = shouldPreventSleep
            isProtectionVerified = true
            lastStatusMessage = nil
        } catch {
            isProtectionVerified = true
            lastStatusMessage = "Lid-close protection could not be enabled. \(error.localizedDescription)"
        }
    }

    func setSharesRemoteModeWithAgents(_ shouldShare: Bool) {
        UserDefaults.standard.set(shouldShare, forKey: Self.remoteModePreferenceKey)
        sharesRemoteModeWithAgents = shouldShare
        synchronizeRemoteModeInstructions()
    }

    func showShortcutSetup() {
        if onboardingWindowController == nil {
            let windowController = OnboardingWindowController(controller: self) { [weak self] in
                self?.onboardingWindowController?.close()
            }

            windowController.onClose = { [weak self] in
                self?.onboardingWindowController = nil
            }
            onboardingWindowController = windowController
        }

        onboardingWindowController?.show()
    }

    func updateShortcut(_ hotKey: HotKey) {
        currentHotKey = hotKey
        hotKey.save()
        overlayCoordinator.updateHotKey(hotKey)

        if !hotKeyMonitor.updateHotKey(hotKey) {
            lastStatusMessage = "Could not register \(hotKey.displayString)."
            currentHotKey = .defaultAwakeLock
            currentHotKey.save()
            overlayCoordinator.updateHotKey(.defaultAwakeLock)
            _ = hotKeyMonitor.updateHotKey(.defaultAwakeLock)
            return
        }

        lastStatusMessage = nil
    }

    func useDefaultShortcut() {
        updateShortcut(.defaultAwakeLock)
    }

    private func handleScreenConfigurationChange() {
        guard isActive else { return }
        if showOverlayWhenActive {
            overlayCoordinator.synchronizeWithCurrentScreens()
        }
        verifyProtectionNow()
    }

    private func handleUnexpectedOverlayClose() {
        deactivate()
        lastStatusMessage = "Awake Lock ended because an overlay closed unexpectedly."
    }

    private func startVerificationLoop() {
        verificationTask?.cancel()
        verificationTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled else { return }
                self?.verifyProtectionNow()
            }
        }
    }

    private func verifyProtectionNow() {
        guard isActive else { return }

        do {
            try sleepAssertionController.verifyAndRepair()
            if !isProtectionVerified {
                isProtectionVerified = true
                lastStatusMessage = nil
            }
        } catch {
            let message = "Awake Lock stopped after protection could not be repaired. \(error.localizedDescription)"
            deactivate()
            lastStatusMessage = message
        }
    }

    private func shutdownForTermination() {
        if isActive {
            deactivate()
        } else {
            sleepAssertionController.deactivate()
            removeRemoteModeInstructions()
        }
    }

    private static let opensAtLoginPreferenceKey = "opensAtLogin"
    private static let showOverlayPreferenceKey = "showOverlayWhenActive"
    private static let preventLidClosedSleepPreferenceKey = "preventLidClosedSleep"
    private static let remoteModePreferenceKey = "sharesRemoteModeWithAgents"

    private func configureOverlayPreference() {
        if UserDefaults.standard.object(forKey: Self.showOverlayPreferenceKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.showOverlayPreferenceKey)
        }

        showOverlayWhenActive = UserDefaults.standard.bool(forKey: Self.showOverlayPreferenceKey)
        preventsLidClosedSleep = UserDefaults.standard.bool(
            forKey: Self.preventLidClosedSleepPreferenceKey
        )
    }

    private func configureLaunchAtLogin() {
        if UserDefaults.standard.object(forKey: Self.opensAtLoginPreferenceKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.opensAtLoginPreferenceKey)
        }

        let shouldOpenAtLogin = UserDefaults.standard.bool(forKey: Self.opensAtLoginPreferenceKey)
        applyLaunchAtLoginPreference(shouldOpenAtLogin, reportsSuccess: false)
    }

    private func configureRemoteModePreference() {
        if UserDefaults.standard.object(forKey: Self.remoteModePreferenceKey) == nil {
            UserDefaults.standard.set(true, forKey: Self.remoteModePreferenceKey)
        }

        sharesRemoteModeWithAgents = UserDefaults.standard.bool(forKey: Self.remoteModePreferenceKey)
    }

    private func synchronizeRemoteModeInstructions() {
        do {
            try remoteModeInstructionsManager.setRemoteModeActive(
                isActive && sharesRemoteModeWithAgents
            )
        } catch {
            lastStatusMessage = "Could not update the global AGENTS.md: \(error.localizedDescription)"
        }
    }

    private func removeRemoteModeInstructions() {
        do {
            try remoteModeInstructionsManager.setRemoteModeActive(false)
        } catch {
            lastStatusMessage = "Could not remove Remote Mode from the global AGENTS.md: \(error.localizedDescription)"
        }
    }

    private func applyLaunchAtLoginPreference(
        _ shouldOpenAtLogin: Bool,
        reportsSuccess: Bool
    ) {
        launchAtLoginStatusMessage = nil

        do {
            if shouldOpenAtLogin {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLoginStatusMessage = "Could not update Open at Login: \(error.localizedDescription)"
        }

        refreshLaunchAtLoginStatus()

        if reportsSuccess, launchAtLoginStatusMessage == nil {
            launchAtLoginStatusMessage = opensAtLogin ? "InsomniMac will open at login." : "InsomniMac will not open at login."
        }
    }

    private func refreshLaunchAtLoginStatus() {
        switch SMAppService.mainApp.status {
        case .enabled:
            opensAtLogin = true
        case .requiresApproval:
            opensAtLogin = false
            launchAtLoginStatusMessage = "Open at Login needs approval in System Settings."
        case .notFound:
            opensAtLogin = false
            launchAtLoginStatusMessage = "Move InsomniMac to Applications to enable Open at Login."
        case .notRegistered:
            opensAtLogin = false
        @unknown default:
            opensAtLogin = false
        }
    }

}
