//
//  ChartData.swift
//  Embr
//
//  Created by Blaine Miller on 9/28/24.
//

import Foundation

enum ChartCategory: String, CaseIterable, Codable {
    case payingExtra = "Paying Extra"
    case payingMinimums = "Paying Minimums"
}

struct ChartPoint: Codable, Identifiable {
    var id: UUID { UUID() }
    let category: ChartCategory
    let month: Date
    let amount: Double
}

@Observable
class ChartData: ObservableObject {
    init(_ data: [ChartPoint] = []) {
        self.data = data
    }
    
    public var data: [ChartPoint] = []
    
    public static var sampleData: [ChartPoint] = [
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(1), amount: 35577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(1), amount: 35577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(2), amount: 31251.72),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(2), amount: 34577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(3), amount: 25992.17),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(3), amount: 33577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(4), amount: 19337.66),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(4), amount: 32577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(5), amount: 12555.22),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(5), amount: 30577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(6), amount: 6492.65),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(6), amount: 28577.34),
        ChartPoint(category: .payingExtra, month: Date().getStartofMonthWithOffset(7), amount: 0.00),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(7), amount: 26577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(9), amount: 24577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(10), amount: 22577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(11), amount: 19577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(12), amount: 16577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(13), amount: 13577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(14), amount: 10577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(15), amount: 7577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(16), amount: 3577.34),
        ChartPoint(category: .payingMinimums, month: Date().getStartofMonthWithOffset(17), amount: 0.00),
    ]
}

extension Date {
    func getStartofMonthWithOffset(_ offset: Int) -> Date {
        let components:NSDateComponents = Calendar.current.dateComponents([.year, .month], from: self) as NSDateComponents
        components.month += offset
        return Calendar.current.date(from: components as DateComponents) ?? Date()
    }
}
