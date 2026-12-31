import Combine
import SwiftUI
import StoreKit

@main struct Lodestar: App {
    @StateObject var store = Store()
    @Environment(\.scenePhase) var phase
    var body: some Scene {
        WindowGroup {
            Root().environmentObject(store).transaction { if store.clock.reduce { $0.disablesAnimations = true } }
                .preferredColorScheme(store.clock.theme == "Warm Paper" ? .light : .dark)
                .tint(store.clock.theme == "Warm Paper" ? .indigo : .mint)
                .onChange(of:phase) { _,p in if p == .active { store.tick(); store.schedule() } }
                .alert("Lodestar",isPresented:Binding(get:{store.error != nil},set:{if !$0 { store.error = nil }})) {
                    Button("OK") {}
                } message: { Text(store.error ?? "") }
        }
    }
}
struct Root: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) var phase
    let pulse = Timer.publish(every:0.5,on:.main,in:.common).autoconnect()
    var body: some View {
        TabView {
            NavigationStack { Home() }.tabItem { Label("Timer",systemImage:"timer") }
            NavigationStack { Tasks() }.tabItem { Label("Tasks",systemImage:"checklist") }
            NavigationStack { Insights() }.tabItem { Label("Insights",systemImage:"chart.bar.fill") }
            NavigationStack { Preferences() }.tabItem { Label("You",systemImage:"person.fill") }
        }.onReceive(pulse) { _ in if phase == .active { store.tick() } }
    }
}
func timeString(_ seconds:Int)->String {
    let mins = String(format:"%02d:%02d",seconds/60%60,seconds%60)
    return seconds >= 3600 ? String(format:"%02d:",seconds/3600)+mins : mins
}
struct Home: View {
    @Environment(\.dynamicTypeSize) private var textSize
    @EnvironmentObject var store: Store
    @State var editing = false
    var c:ClockState { store.clock }
    var today: Int { c.focusLogs.filter { Calendar.current.isDateInToday($0.date) }.reduce(0){$0+$1.seconds}/60 }
    var base:Color {
        if c.contrast {return c.theme == "Warm Paper" ? .white : .black}
        switch c.theme {
        case "Warm Paper": return Color(red:1,green:0.97,blue:0.91)
        case "Quiet Aurora": return Color(red:0.02,green:0.18,blue:0.19)
        default: return Color(red:0.04,green:0.085,blue:0.18)
        }
    }
    var body:some View {
        ScrollView {
            VStack(spacing:20) {
                if !c.active && c.phase != .ready {
                    Picker("Mode",selection:Binding(get:{c.mode},set:{v in store.apply { state,_ in state.reset(v) }})) {
                        ForEach([Stage.focus,.timer,.watch],id:\.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                }
                TimelineView(.periodic(from:.now,by:0.5)) { _ in
                    let s = c.display(Stamp())
                    ZStack {
                        Circle().fill(.primary.opacity(0.035)).stroke(.primary.opacity(0.12),lineWidth:6)
                        Circle().trim(from:0,to:c.active && c.duration>0 ? max(0,1-Double(s)/c.duration) : 0)
                            .stroke(.tint,style:StrokeStyle(lineWidth:7,lineCap:.round)).rotationEffect(.degrees(-90))
                        VStack(spacing:10) {
                            Text(c.stage.rawValue.uppercased()).font(.caption.bold()).tracking(2)
                            Text(timeString(s)).font(.system(size:60,weight:.light,design:.rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.45)
                            Text(c.phase == .idle ? "Ready when you are" : c.phase.rawValue.capitalized).foregroundStyle(.secondary)
                        }.padding(24)
                    }.frame(maxWidth:300).aspectRatio(1,contentMode:.fit).padding(5)
                }
                HStack { Label("Today’s focus",systemImage:"sparkles");Spacer();Text("\(today) min").bold() }
                    .padding().background(.primary.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
                controls
                if !c.active && c.phase != .ready { presets }
            }.padding()
        }.background(base.gradient).navigationTitle(c.phase == .idle ? (textSize.isAccessibilitySize ? "Lodestar" : "Make time count.") : c.stage.rawValue)
        .navigationBarTitleDisplayMode(textSize.isAccessibilitySize ? .inline : .large)
        .toolbar { Button("Routine",systemImage:"slider.horizontal.3"){editing = true} }
        .sheet(isPresented:$editing){NavigationStack{Routine()}}
    }
    @ViewBuilder var controls:some View {
        let label = c.phase == .running ? "Pause" : c.phase == .paused ? "Resume" : "Start "+c.stage.rawValue.lowercased()
        Button { store.apply { s,t in if s.phase == .running {s.pause(t)} else {s.start(t)} } } label:{
            Label(label,systemImage:c.phase == .running ? "pause.fill":"play.fill").frame(maxWidth:.infinity).bold()
        }.buttonStyle(.borderedProminent).controlSize(.large)
        if c.active || c.phase == .ready || c.phase == .finished {
            HStack {
                if c.mode == .watch && c.active {Button("Finish"){store.apply { s,t in s.advance(t,skipped:false) }}}
                if c.mode == .timer && c.active {Button("+5 min"){store.apply { s,_ in s.duration += 300 }}}
                if c.mode == .focus && c.active {Button("Skip"){store.apply { s,t in s.advance(t,skipped:true) }}}
                Button("Reset"){store.apply { s,_ in s.reset(s.mode) }}
            }.buttonStyle(.bordered)
        }
    }
    @ViewBuilder var presets: some View {
        if c.mode == .focus {
            HStack {
                ForEach([25,50,5],id:\.self){m in Button(m == 5 ? "5 min":"\(m) / \(m/5)") {
                    store.clock.focus = m; store.clock.short = m == 50 ? 10:5
                }}
                Button("Custom"){editing = true}
            }.buttonStyle(.bordered)
            Picker("Link a task",selection:$store.clock.selected) {
                Text("No task").tag(UUID?.none)
                ForEach(c.tasks.filter{!$0.done}) { Text($0.title).tag(Optional($0.id)) }
            }.pickerStyle(.menu)
        } else if c.mode == .timer {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3)){
                ForEach([5,10,15,30,45,60],id:\.self){m in Button("\(m) min"){store.clock.quick = m*60}}
            }.buttonStyle(.bordered)
            Button("Stretch · 8 min"){store.clock.quick = 480}
            ForEach([3600,60,1],id:\.self){unit in
                let v = c.quick/unit % (unit == 3600 ? 24:60)
                Stepper("\(v) "+(unit == 3600 ? "hours":unit == 60 ? "minutes":"seconds"),value:Binding(get:{v},set:{n in store.clock.quick = max(1,c.quick+(n-v)*unit)}),in:0...(unit == 3600 ? 23:59))
            }
        }
    }
}
