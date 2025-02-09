//
//  ChartView.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//
import SwiftUI
import Charts

struct ChartView: View {
    @ObservedObject var dataCollection: ChartData
    @State private var selectedMonth: Date?
    
    let currencyRegion: String = Locale.current.currency?.identifier ?? "USD"
    var body: some View {
        Chart {
            ForEach(dataCollection.data) { point in
                LineMark(
                    x: .value("Month", point.month),
                    y: .value("Total", point.amount)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(by: .value("Category", point.category.rawValue))
                
                if let selectedMonth,
                   let item = dataCollection.data.first(where: { $0.month.isInSameMonth(as: selectedMonth) }) {
                    let maxMonth = dataCollection.data.map {$0.month}.max()?.timeIntervalSince1970 ?? 0
                    let minMonth = dataCollection.data.map {$0.month}.min()?.timeIntervalSince1970 ?? 0
                    let dataRange = maxMonth - minMonth
                    let dataSegments = dataRange / 3
                    let currentMonth = item.month.timeIntervalSince1970  - minMonth
                    PointMark(x: .value("Month", selectedMonth), y: .value("above the floor", 0))
                           .foregroundStyle(.primary.opacity(0.2))
                           .annotation(
                            position:  currentMonth > dataSegments * 1 && currentMonth < dataSegments * 2 ? .top : (currentMonth <= dataSegments ? .topTrailing : .topLeading),
                               alignment: .center, spacing: 0
                           ) {
                               VStack(alignment: .leading) {

                                   Text(item.month, format: .dateTime.month().year())
                                               .font(.headline)
                                   
                                   Text("Balance" + (dataCollection.data.filter({$0.month == item.month}).count > 1 ? "s" : ""))
                                               .font(.headline)
                                           Divider()
                                   
                                   ForEach(dataCollection.data.filter({$0.month == item.month})) { point in
                                               
                                       Text("\(point.category.rawValue)")
                                       Text("\(point.amount, format: .currency(code: currencyRegion))")
                                    }
                                }.padding()
                                   .background(Color(uiColor: .tertiarySystemBackground))
                                   .cornerRadius(   10)
                           }
                           .accessibilityHidden(true)
                   }
            }
        }
        .chartYAxis {
            AxisMarks(
                format: .currency(code: currencyRegion)
            )
        }.chartXAxis {
            AxisMarks(format: .dateTime.month().year())
        }
        .chartXScale(domain: (dataCollection.data.map {$0.month}.min() ?? Date().getStartofMonthWithOffset(0))...(dataCollection.data.map{$0.month}.max() ?? Date().getStartofMonthWithOffset(3)))

        .chartGesture { (chartProxy: ChartProxy) in
            SpatialTapGesture().onEnded { value in
                print("tapped at \(value.location)")
                if let index = chartProxy.value(atX: value.location.x, as: Date.self) {
                   selectedMonth = index
                } else {
                    selectedMonth = nil
                }
            }
            
//            GeometryReader { geometry in
//                            Rectangle()
//                                .fill(Color.clear)
//                                .contentShape(Rectangle())
//                                .gesture(
//                                    DragGesture()
//                                        .onChanged { value in
//                                            let currentX = value.location.x - geometry[chartProxy.plotFrame!].origin.x
//                                            guard currentX >= 0, currentX < chartProxy.plotSize.width else {
//                                                return
//                                            }
//                                            
//                                            guard let index = chartProxy.value(atX: currentX, as: Date.self) else {
//                                                return
//                                            }
//                                            selectedMonth = index
//                                        }
//                                        .onEnded { _ in
//                                            selectedMonth = nil
//                                        }
//                                )
//                        }
        }
        .chartOverlay(alignment: .bottom) { _ in
            if let selectedMonth {
//                Rectangle()
//               .fill(Color.clear)
//               .contentShape(Rectangle())
            }
        }.padding()
    }
}

extension Date {

    
    func isEqual(to date: Date, toGranularity component: Calendar.Component, in calendar: Calendar = .current) -> Bool {
        calendar.isDate(self, equalTo: date, toGranularity: component)
    }
    func isInSameMonth(as date: Date) -> Bool { isEqual(to: date, toGranularity: .month) }
        
}


#Preview {
    ChartView(dataCollection: ChartData(ChartData.sampleData))
}
