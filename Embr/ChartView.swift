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
                                   
                                   Text(dataCollection.data.filter({$0.month == item.month}).count > 1 ? "Balances" : "Balance")
                                               .font(.headline)
                                           Divider()
                                   
                                   ForEach(dataCollection.data.filter({$0.month == item.month})) { point in
                                               
                                       Text(point.category.localizedName)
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
        .chartForegroundStyleScale([
            ChartCategory.payingExtra.rawValue: Color.blue,
            ChartCategory.payingMinimums.rawValue: Color.green,
        ])
        // Custom legend: the default Charts legend renders its labels in the
        // secondary color, which "nearly fails" the accessibility contrast
        // audit on the card background. Use primary-colored labels instead.
        .chartLegend(position: .bottom, alignment: .leading) {
            HStack(spacing: 12) {
                legendItem(ChartCategory.payingExtra.localizedName, color: .blue)
                legendItem(ChartCategory.payingMinimums.localizedName, color: .green)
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
                if let index = chartProxy.value(atX: value.location.x, as: Date.self) {
                   selectedMonth = index
                } else {
                    selectedMonth = nil
                }
            }
        }.padding()
    }

    private func legendItem(_ title: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(title)
                .font(.caption)
                .foregroundStyle(.primary)
        }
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
