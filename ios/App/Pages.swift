import SwiftUI
import StoreKit
struct Routine: View {
    @EnvironmentObject var store:Store
    @Environment(\.dismiss) var dismiss
    var body:some View {
        let c = store.clock
        Form {
            Stepper("Focus · \(c.focus) min",value:$store.clock.focus,in:1...180)
            Stepper("Short break · \(c.short) min",value:$store.clock.short,in:1...60)
            Stepper("Long break · \(c.long) min",value:$store.clock.long,in:1...120)
            Stepper("Long break every \(c.cadence)",value:$store.clock.cadence,in:2...12)
            Toggle("Auto-start breaks",isOn:$store.clock.autoRest)
            Toggle("Auto-start focus",isOn:$store.clock.autoWork)
            Toggle("Haptic feedback",isOn:$store.clock.haptics)
            Text("If iOS suspends Lodestar, the next stage begins when you return. Changes to durations apply to the next stage.").font(.footnote)
        }.navigationTitle("Routine").toolbar{Button("Done"){dismiss()}}
    }
}
struct Tasks: View {
    @EnvironmentObject var store:Store
    @State var name = ""
    @State var tag = ""
    @State var estimate = 1
    var body:some View {
        Form {
            Section("New task"){
                TextField("Task name",text:$name)
                TextField("Tag",text:$tag)
                Stepper("Estimate · \(estimate) sessions",value:$estimate,in:1...99)
                Button("Add task"){
                    store.clock.tasks.append(Goal(title:name,tag:tag,estimate:estimate))
                    name = ""; tag = ""; estimate = 1
                }.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            ForEach(store.clock.tasks){task in
                let n = store.clock.focusLogs.filter{$0.task == task.id}.count
                Button {
                    guard let i=store.clock.tasks.firstIndex(where:{$0.id==task.id}) else{return}
                    store.clock.tasks[i].done.toggle()
                    if store.clock.selected == task.id && !store.clock.active {store.clock.selected=nil}
                } label:{
                    HStack {
                        Image(systemName: task.done ? "checkmark.circle.fill":"circle")
                        VStack(alignment:.leading){
                            Text(task.title).strikethrough(task.done)
                            Text("\(task.tag) · \(n)/\(task.estimate) sessions").font(.caption)
                        }
                    }
                }
            }
        }.navigationTitle("Tasks")
    }
}
struct Insights: View {
    @EnvironmentObject var store:Store
    @State var days = 7
    let cal = Calendar.current
    var body:some View {
        let logs = store.clock.focusLogs
        let today = cal.startOfDay(for:Date())
        let daily = Dictionary(grouping:logs){cal.startOfDay(for:$0.date)}.mapValues{$0.reduce(0){$0+$1.seconds}/60}
        let minutes = (0..<(max(days*2+28,daily.count+2))).map {daily[cal.date(byAdding:.day,value: -$0,to:today)!] ?? 0}
        let hours = Dictionary(grouping:logs){cal.component(.hour,from:$0.date)}.mapValues{$0.reduce(0){$0+$1.seconds}}
        List {
            Picker("Period",selection:$days) {
                Text("Week").tag(7); Text("Month").tag(30); Text("Year").tag(365)
            }.pickerStyle(.segmented)
            Section("Last \(days) days"){
                Text("\(minutes.prefix(days).reduce(0,+)) focus minutes").font(.title2.bold())
                Text("Previous period · \(minutes.dropFirst(days).prefix(days).reduce(0,+)) min")
                HStack(alignment:.bottom,spacing:1) {
                    let peak = Double(max(1,minutes.prefix(days).max() ?? 1))
                    ForEach((0..<days).reversed(),id:\.self){i in
                        Rectangle().fill(.tint).frame(height:max(1,80*Double(minutes[i])/peak))
                    }
                }.accessibilityLabel("Daily focus minutes, oldest to newest")
            }
            Section("Past 28 days") {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
                    ForEach((0..<28).reversed(),id:\.self){i in
                        RoundedRectangle(cornerRadius:4).fill(.tint.opacity(min(1,0.12+Double(minutes[i])/60))).frame(height:26)
                            .accessibilityLabel("\(i) days ago, \(minutes[i]) minutes")
                    }
                }
            }
            Section("All time"){
                Text("\(logs.count) focus sessions")
                Text("\(minutes.dropFirst(minutes[0]==0 ? 1:0).prefix(while:{$0>0}).count) day streak")
                if let h = hours.max(by:{$0.value<$1.value})?.key { Text(String(format:"Most focused at %02d:00",h)) }
            }
            Section("Constellations"){
                ForEach([1,5,10,25,50,100],id:\.self){k in
                    Label("\(k) sessions",systemImage:logs.count>=k ? "star.fill":"star").foregroundStyle(logs.count>=k ? Color.orange:Color.secondary)
                }
            }
        }.navigationTitle("Insights")
    }
}
struct Preferences: View {
    @EnvironmentObject var store:Store
    @Environment(\.requestReview) var review
    @State var deleting = false
    var body:some View {
        Form {
            Section("Appearance"){
                Picker("Theme",selection:$store.clock.theme) {
                    ForEach(["Midnight Orbit","Quiet Aurora","Warm Paper"],id:\.self){Text($0)}
                }
                Toggle("High contrast",isOn:$store.clock.contrast)
                Toggle("Reduce motion",isOn:$store.clock.reduce)
            }
            Section("Session alerts") {
                Toggle("Notifications",isOn:Binding(get:{store.clock.alerts},set:{on in
                    if on {store.requestAlerts()} else {store.clock.alerts=false;store.schedule()}
                }))
                Toggle("Sound",isOn:$store.clock.sound).onChange(of:store.clock.sound){store.schedule()}
                Picker("Chime",selection:$store.clock.tone) {
                    Text("Chime").tag("chime");Text("Gentle").tag("gentle_chime");Text("Bell").tag("bell")
                }.onChange(of:store.clock.tone){store.schedule()}
                Toggle("Haptic feedback",isOn:$store.clock.haptics)
                Link("iPhone notification settings",destination:URL(string:UIApplication.openNotificationSettingsURLString)!)
            }
            Section("Your data") {
                Text("Tasks, settings and history stay on this device unless you share them or back up your phone. No account, ads or analytics.")
                ShareLink(item:store.clock.csv){Label("Share history as CSV text",systemImage:"square.and.arrow.up")}
                Button("Clear history",role:.destructive){deleting=true}
            }
            Section("Lodestar") {
                Link("Send feedback",destination:URL(string:"mailto:support@covenantsstudio.com?subject=Lodestar")!)
                Button("Rate Lodestar"){review()}
            }
        }.navigationTitle("Preferences").confirmationDialog("Clear all session history?",isPresented:$deleting,titleVisibility:.visible){
            Button("Clear history",role:.destructive){store.clock.entries=[]}
        }
    }
}
