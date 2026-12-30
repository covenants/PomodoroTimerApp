import Foundation
var count = 0
func expect(_ value: Bool, _ line: Int = #line) {
    precondition(value, "Failed at line \(line)"); count += 1
}
func t(_ s: Double) -> Stamp { Stamp(wall: Date(timeIntervalSince1970:10000+s),uptime: 3000+s) }
var c = ClockState()
c.focus = 1; c.cadence = 2
let task = Goal(title:"Read")
c.tasks = [task]; c.selected = task.id
c.start(t(0)); c.start(t(10)); expect(c.display(t(12)) == 48)
c.pause(t(13)); expect(c.display(t(66)) == 47)
c.start(t(66))
c = try JSONDecoder().decode(ClockState.self,from:JSONEncoder().encode(c))
expect(c.display(t(112)) == 1)
expect(c.check(t(113))); expect(!c.check(t(114)))
expect(c.phase == .ready && c.stage == .short)
expect(c.entries.count == 1 && c.entries[0].task == task.id)
c.start(t(120)); c.advance(t(130),skipped:true)
expect(c.stage == .focus && c.entries.count == 1)
c.autoRest = true; c.autoWork = true; c.start(t(150))
expect(c.check(t(240))); expect(c.stage == .long && c.phase == .running)
expect(c.display(t(240)) == 900); expect(c.entries.last?.date == t(210).wall)
expect(c.check(t(1140))); expect(c.stage == .focus && c.phase == .running)
c.reset(.timer); c.quick = 7; c.start(t(0)); c.duration += 300
expect(c.display(t(6)) == 301); c.pause(t(307)); expect(c.phase == .finished)
expect(c.focusLogs.count == 2); expect(c.csv.contains(task.id.uuidString))
c.reset(.watch); c.start(t(0)); c.pause(t(7)); c.start(t(9))
expect(c.display(t(11)) == 9)
c.advance(t(12),skipped:false); expect(c.entries.last?.seconds == 10)
c.reset(.timer); c.start(t(1)); expect(c.check(Stamp(wall:t(35).wall,uptime:1)))
c.reset(.focus); c.start(t(0)); expect(c.display(Stamp(wall:t(3600).wall,uptime:3002)) == 58)
c.reset(.watch); c.start(t(5)); c.advance(t(16),skipped:false)
expect(c.display(t(18)) == 11)
print("\(count) checks passed")
