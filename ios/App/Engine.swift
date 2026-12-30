import Foundation

struct Goal: Identifiable, Codable {
    var id = UUID()
    var title: String
    var tag = ""
    var estimate = 1
    var done = false
}
struct Entry: Identifiable, Codable {
    var id: UUID
    var date: Date
    var seconds: Int
    var task: UUID?
    var kind: Stage
}
enum Stage: String, Codable, CaseIterable {
    case focus = "Focus", timer = "Timer", watch = "Stopwatch"
    case short = "Short break", long = "Long break"
    var rest: Bool { self == .short || self == .long }
}
enum Phase: String, Codable { case idle, ready, running, paused, finished }
struct Stamp {
    var wall = Date()
    var uptime = ProcessInfo.processInfo.systemUptime
}
struct ClockState: Codable {
    var mode = Stage.focus, stage = Stage.focus
    var phase = Phase.idle
    var focus = 25, short = 5, long = 15, cadence = 4, quick = 300
    var autoRest = false, autoWork = false
    var elapsed = 0.0, duration = 0.0
    var wall = Date(), uptime = 0.0
    var completed = 0, token = UUID()
    var tasks = [Goal](), entries = [Entry]()
    var selected: UUID?
    var theme = "Midnight Orbit", tone = "chime"
    var alerts = false, sound = true, haptics = true, contrast = false, reduce = false
    var active: Bool { phase == .running || phase == .paused }
    var target: Double {
        switch stage {
        case .focus: Double(focus*60)
        case .short: Double(short*60)
        case .long: Double(long*60)
        case .timer: Double(quick)
        case .watch: 0
        }
    }
    func used(_ now: Stamp) -> Double {
        guard phase == .running else { return elapsed }
        let delta = now.uptime >= uptime ? now.uptime-uptime : now.wall.timeIntervalSince(wall)
        return elapsed + max(0,delta)
    }
    func display(_ now: Stamp) -> Int {
        if stage == .watch { return phase == .finished ? (entries.last?.seconds ?? 0) : Int(used(now)) }
        if phase == .finished { return 0 }
        return active ? max(0,Int(ceil(duration-used(now)))) : Int(target)
    }
    mutating func reset(_ next: Stage) {
        mode = next; stage = next; completed = 0; phase = .idle
        elapsed = 0; duration = 0; token = UUID()
    }
    mutating func start(_ now: Stamp) {
        guard phase != .running else { return }
        if phase != .paused { elapsed = 0; duration = target; token = UUID() }
        wall = now.wall; uptime = now.uptime; phase = .running
    }
    mutating func pause(_ now: Stamp) {
        guard phase == .running, !check(now) else { return }
        elapsed = used(now); phase = .paused
    }
    mutating func advance(_ now: Stamp, skipped: Bool) {
        guard active else { return }
        let old = stage
        if !skipped {
            entries.append(Entry(id: token, date: now.wall, seconds: Int(old == .watch ? used(now) : duration),
                                 task: old == .focus ? selected : nil, kind: old))
        }
        elapsed = 0; duration = 0; token = UUID()
        if old == .timer || old == .watch { phase = .finished; return }
        if old == .focus {
            if !skipped { completed += 1 }
            stage = !skipped && completed % cadence == 0 ? .long : .short
        } else { stage = .focus }
        phase = .ready
        if !skipped && (old.rest ? autoWork : autoRest) { start(now) }
    }
    @discardableResult mutating func check(_ now: Stamp) -> Bool {
        guard phase == .running, stage != .watch, used(now) >= duration else { return false }
        var end = now
        let late = used(now)-duration
        end.wall.addTimeInterval(-late)
        advance(end, skipped:false)
        // Never reward unattended stages while the process was suspended.
        if phase == .running { wall = now.wall }
        return true
    }
    var focusLogs: [Entry] { entries.filter { $0.kind == .focus } }
    var csv: String {
        let format = ISO8601DateFormatter()
        return "Date,Stage,Seconds,Task ID\n" + entries.map {
            [format.string(from:$0.date),$0.kind.rawValue,String($0.seconds),$0.task?.uuidString ?? ""].joined(separator:",")
        }.joined(separator:"\n")
    }
}
