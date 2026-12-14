import UIKit
import MediaPlayer
import UserNotifications

enum LockMode: String, CaseIterable {
    case off = "Off"
    case notification = "Notification"
    case player = "Now Playing"

    static let key = "interval.lockMode.v1"
    static var current: Self {
        Self(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .off
    }
}

struct LockPhase {
    let id: String
    let title: String
    let detail: String
    let duration: Int
    let elapsed: Double
    let running: Bool
    var timed: Bool { duration > 0 }
    var remaining: Int { max(0, Int(ceil(Double(duration)-elapsed))) }
    var fingerprint: String { "\(id)/\(duration)/\(running)" }

    func notice(at date: Date) -> String {
        if !timed { return detail }
        let end = date.addingTimeInterval(Double(duration)-elapsed)
        let time = end.formatted(date: .omitted, time: .standard)
        return "\(clockText(remaining)) left at posting · Ends \(time)\n\(detail)"
    }
}

@MainActor
final class LockScreen: NSObject, UNUserNotificationCenterDelegate {
    static let shared = LockScreen()
    private let noticeID = "nl.madebysura.interval.current"
    private let nextID = "interval.next"
    private let doneID = "interval.completedSet"
    private var owner: UUID?
    private var phase: LockPhase?
    private var token = UUID()
    private var advance: (() -> Void)?
    private var pause: (() -> Void)?
    private var resume: (() -> Void)?
    private var handlers: [(MPRemoteCommand, Any)] = []
    private var background = false
    private var lastSecond: Int?

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let categories = [(nextID,"Next"),(doneID,"Set done")].map { id,title in
            UNNotificationCategory(identifier: id,
                actions: [UNNotificationAction(identifier: id, title: title, options: [])],
                intentIdentifiers: [], options: [])
        }
        center.getNotificationCategories { existing in
            let ids = Set(categories.map(\.identifier))
            center.setNotificationCategories(Set(existing.filter { !ids.contains($0.identifier) }).union(categories))
        }
        clearNotice()
    }

    private func clearNotice() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [noticeID])
        center.removeDeliveredNotifications(withIdentifiers: [noticeID])
    }

    func visibility(_ id: UUID, background: Bool) {
        guard owner == id, self.background != background else { return }
        self.background = background
        if LockMode.current == .notification { publishNotice() }
    }

    func update(_ id: UUID, _ state: LockPhase, advance: @escaping () -> Void,
                pause: @escaping () -> Void, resume: @escaping () -> Void) {
        let mode = LockMode.current
        guard mode != .off else { return }
        let changed = owner != id || state.fingerprint != phase?.fingerprint
        if owner != id {
            if let old = owner { stop(old) }
            owner = id
            background = UIApplication.shared.applicationState == .background
        }
        if changed {
            token = UUID()
            self.advance = advance
            self.pause = pause
            self.resume = resume
        }
        let jumped = state.remaining > (phase?.remaining ?? Int.max)
        phase = state
        if mode == .notification {
            if changed || jumped { publishNotice() }
        } else if state.timed {
            if changed || lastSecond != state.remaining { publishPlayer(state) }
        } else {
            removePlayer()
        }
    }

    func stop(_ id: UUID) {
        guard owner == id else { return }
        owner = nil
        token = UUID()
        phase = nil
        advance = nil
        pause = nil
        resume = nil
        if LockMode.current == .notification { clearNotice() }
        removePlayer()
    }

    private func publishNotice() {
        clearNotice()
        guard background, let phase, phase.running, !phase.timed || phase.remaining > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Interval · \(phase.title)"
        content.body = phase.notice(at: Date())
        content.userInfo = ["phase": token.uuidString]
        content.categoryIdentifier = phase.timed ? nextID : doneID
        content.sound = nil
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: noticeID, content: content, trigger: nil),
            withCompletionHandler: nil)
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse, withCompletionHandler completion: @escaping () -> Void) {
        let request = response.notification.request
        let action = response.actionIdentifier
        let key = request.content.userInfo["phase"] as? String
        let id = request.identifier
        Task { @MainActor in
            defer { completion() }
            guard id == self.noticeID, self.token.uuidString == key,
                  let phase = self.phase, phase.running,
                  action == (phase.timed ? self.nextID : self.doneID) else { return }
            self.advance?()
        }
    }

    private func publishPlayer(_ state: LockPhase) {
        if handlers.isEmpty {
            let center = MPRemoteCommandCenter.shared()
            bind(center.nextTrackCommand) { $0.advance?() }
            bind(center.playCommand) { $0.resume?() }
            bind(center.pauseCommand) { $0.pause?() }
            bind(center.togglePlayPauseCommand) { player in
                if player.phase?.running == true { player.pause?() } else { player.resume?() }
            }
        }
        lastSecond = state.remaining
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "\(clockText(state.remaining)) · \(state.title)",
            MPMediaItemPropertyArtist: state.detail,
            MPMediaItemPropertyPlaybackDuration: Double(state.duration),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: max(0,state.elapsed),
            MPNowPlayingInfoPropertyPlaybackRate: state.running ? 1.0 : 0.0
        ]
    }

    private func bind(_ command: MPRemoteCommand, action: @escaping @MainActor (LockScreen) -> Void) {
        command.isEnabled = true
        let handle = command.addTarget { [weak self] _ in
            Task { @MainActor in
                if let self, self.phase?.timed == true { action(self) }
            }
            return .success
        }
        handlers.append((command,handle))
    }

    private func removePlayer() {
        guard !handlers.isEmpty else { return }
        for (command, handle) in handlers { command.removeTarget(handle) }
        handlers.removeAll()
        lastSecond = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }
}
