import SwiftUI
import AVFoundation
import UserNotifications

@MainActor final class Store: ObservableObject {
    @Published var error: String?
    @Published var clock: ClockState { didSet { persist() } }
    private let url: URL
    private var player: AVAudioPlayer?
    private var blocked = false
    private var alerts: UNUserNotificationCenter { .current() }
    init() {
        url = URL.applicationSupportDirectory.appending(path:"Lodestar.json")
        clock = ClockState()
        do {
            try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
            if FileManager.default.fileExists(atPath:url.path) {
                clock = try JSONDecoder().decode(ClockState.self,from:Data(contentsOf:url))
            }
        } catch {
            blocked = true
            self.error = "Could not load saved data. The original file has been preserved. Restart the app before continuing."
        }
    }
    func persist() {
        guard !blocked else { return }
        do { try JSONEncoder().encode(clock).write(to:url,options:.atomic) }
        catch { self.error = "Could not save your changes. Check available storage." }
    }
    func requestAlerts() {
        Task {
            do {
                let ok = try await alerts.requestAuthorization(options:[.alert,.sound])
                clock.alerts = ok
                if !ok { error = "Notifications are off. Enable them in iPhone Settings to receive background alerts." }
                schedule()
            } catch { self.error = error.localizedDescription }
        }
    }
    func schedule() {
        alerts.removePendingNotificationRequests(withIdentifiers:["stage"])
        guard clock.alerts, clock.phase == .running, clock.stage != .watch else { return }
        let note = UNMutableNotificationContent()
        note.title = clock.stage.rawValue + " complete"
        note.body = "Open Lodestar to continue."
        if clock.sound { note.sound = UNNotificationSound(named:.init(rawValue:clock.tone+".wav")) }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval:max(1,clock.duration-clock.used(Stamp())),repeats:false)
        alerts.add(.init(identifier:"stage",content:note,trigger:trigger)) { err in
            if let err { Task { @MainActor in self.error = err.localizedDescription } }
        }
    }
    func apply(_ action:(inout ClockState, Stamp)->Void) {
        var next = clock
        action(&next,Stamp())
        clock = next
        schedule()
    }
    func tick() {
        guard clock.phase == .running, clock.stage != .watch, clock.display(Stamp()) == 0 else { return }
        apply { c,t in c.check(t) }
        if clock.haptics { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        if clock.sound, let file = Bundle.main.url(forResource:clock.tone,withExtension:"wav") {
            player = try? AVAudioPlayer(contentsOf:file)
            player?.play()
        }
    }
}
