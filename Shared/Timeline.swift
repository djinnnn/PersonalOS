import SwiftUI
import PersonalCore

struct ScheduleTimeline: View {
    let date:Date; let days:Int;let mode:String;let colorMode:String;let records:[Record];let categories:[Category];let external:[ExternalEvent];let onEdit:(Record)->Void
    private let hourHeight:CGFloat=42
    private let startHour=0
    private let endHour=24
    private let timeLabelWidth:CGFloat=43
    private var width:CGFloat { days==1 ? (mode=="对比" ? 142 : 285) : (mode=="对比" ? 120 : 105) }
    private var modes:[Kind] {mode=="对比" ? [.plan,.actual] : [mode=="计划" ? .plan : .actual]}
    private var height:CGFloat {CGFloat(endHour-startHour)*hourHeight}
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ctx in
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    VStack(alignment:.leading,spacing:0){
                        HStack(spacing:1){Color.clear.frame(width:timeLabelWidth,height:35);ForEach(0..<days,id:\.self){i in VStack(spacing:2){Text(dayAt(i),format:.dateTime.month().day().weekday(.abbreviated)).font(.caption.bold());HStack(spacing:1){ForEach(modes){k in Text(k == .plan ? "计划" : "实际").font(.caption2).frame(width:width)}}}.frame(width:CGFloat(modes.count)*width+CGFloat(modes.count-1))}}
                        ScrollView(.vertical) { HStack(alignment:.top,spacing:1){
                            VStack(spacing:0){ForEach(startHour..<endHour,id:\.self){h in Text(String(format:"%02d:00",h)).font(.caption2.monospacedDigit()).foregroundStyle(.secondary).frame(width:timeLabelWidth,height:hourHeight,alignment:.topTrailing).padding(.trailing,2).id("hour\(h)")}}
                            ForEach(0..<days,id:\.self){i in ForEach(modes){kind in column(day:dayAt(i),kind:kind,now:ctx.date)}}
                        }}.frame(height:355)
                    }.padding(.trailing,3)
                }.frame(height:390).onAppear{let h=Calendar.current.component(.hour,from:ctx.date);proxy.scrollTo("hour\(max(0,h-2))",anchor:.top)}
            }
        }.background(Color.secondary.opacity(0.05),in:RoundedRectangle(cornerRadius:8))
    }
    private func dayAt(_ n:Int)->Date { Calendar.current.date(byAdding:.day,value:n,to:Calendar.current.startOfDay(for:date)) ?? date }
    private func interval(_ day:Date)->DateInterval { Calendar.current.dateInterval(of:.day,for:day) ?? DateInterval(start:day,duration:86400) }
    private func y(_ time:Date,day:Date)->CGFloat { let d=interval(day);return CGFloat(time.timeIntervalSince(d.start)/d.duration)*height }
    private func color(_ r:Record)->Color {
        switch colorMode {
        case "状态": return Color(hex:r.status=="已完成" ? "#7BAF98" : r.status=="进行中" ? "#779AC8" : "#D6AF76")
        case "项目": return Color(hex:CategoryRules.color(for:r,categories:categories,records:records,byProject:true))
        default: return displayColor(r,categories:categories,records:records)
        }
    }
    private struct Block:Identifiable { let id:String;let title:String;let range:TimeSpan;let color:Color;let record:Record?;let allDay:Bool }
    private func blocks(day:Date,kind:Kind,now:Date)->[Block] {
        var result:[Block]=[]
        for r in records where r.type==kind {
            guard let start=r.start,let span=TimeSpan(start:start,end:r.end ?? now).clipped(to:interval(day)) else{continue}
            result.append(Block(id:r.id.uuidString,title:r.text,range:span,color:color(r),record:r,allDay:false))
        }
        if kind == .plan {for e in external {if let span=TimeSpan(start:e.start,end:e.end).clipped(to:interval(day)){result.append(Block(id:e.id,title:e.title,range:span,color:.gray,record:nil,allDay:e.allDay))}}}
        return result.sorted{$0.range.start<$1.range.start}
    }
    // Greedy lanes prevent overlapping blocks from hiding each other.
    private func lanes(_ blocks:[Block])->[(Block,Int)] {var ends:[Date]=[];var result:[(Block,Int)]=[];for b in blocks{if let l=ends.firstIndex(where:{$0<=b.range.start}){ends[l]=b.range.end;result.append((b,l))}else{result.append((b,ends.count));ends.append(b.range.end)}};return result}
    private func column(day:Date,kind:Kind,now:Date)->some View {
        let positioned=lanes(blocks(day:day,kind:kind,now:now));let n=max(1,(positioned.map{$0.1}.max() ?? 0)+1);let laneWidth=width/CGFloat(n)
        return ZStack(alignment:.topLeading){
            Rectangle().fill(.background)
            ForEach(0..<24,id:\.self){h in Rectangle().fill(Color.secondary.opacity(0.15)).frame(height:1).offset(y:CGFloat(h)*hourHeight)}
            ForEach(Array(positioned.enumerated()),id:\.offset){_,entry in let (b,lane)=entry;let top=y(b.range.start,day:day);let h=max(15,y(b.range.end,day:day)-top-1)
                Button{if let r=b.record{onEdit(r)}}label:{VStack(alignment:.leading,spacing:2){Text(b.allDay ? "全天" : b.range.start.formatted(date:.omitted,time:.shortened)).font(.system(size:9)).foregroundStyle(.secondary);Text(b.title).font(.caption.bold()).lineLimit(2)}.padding(4).frame(width:max(1,laneWidth-2),height:h,alignment:.topLeading).background(b.color.opacity(0.2),in:RoundedRectangle(cornerRadius:4)).overlay(alignment:.leading){Rectangle().fill(b.color).frame(width:3)}}.buttonStyle(.plain).disabled(b.record==nil).clipped().offset(x:CGFloat(lane)*laneWidth+1,y:top)
            }
            if interval(day).contains(now) {Rectangle().fill(.red).frame(height:1.5).offset(y:y(now,day:day)).allowsHitTesting(false)}
        }.frame(width:width,height:height).clipped().overlay{Rectangle().strokeBorder(Color.secondary.opacity(0.15),lineWidth:1).allowsHitTesting(false)}
    }
}
