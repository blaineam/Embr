//
//  DebtModel.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import Foundation

struct Debt: Codable, Identifiable {
    var id = UUID()
    var name: String = ""
    var balance: Double = 0
    var interestRate: Double = 0
    var monthlyPayment: Double = 0
    var dueDate: Int = 1
    var reminder: Bool = false
    var startingBalance: Double = 0
    var payoffDate: Date?
    var isolatedChartData: [ChartPoint] = []
    var nextMonthlyPayment: Double?
    
    init() {
        
    }
    
    init(name: String = "", balance: Double = 0, interestRate: Double = 0, monthlyPayment: Double = 0, startingBalance: Double = 0, dueDate: Int = 1, reminder: Bool = false, payoffDate: Date? = nil, isolatedChartData: [ChartPoint] = [], nextMonthlyPayment: Double? = nil) {
        self.name = name
        self.balance = balance
        self.interestRate = interestRate
        self.monthlyPayment = monthlyPayment
        self.startingBalance = startingBalance
        self.dueDate = dueDate
        self.reminder = reminder
        self.payoffDate = payoffDate
        self.isolatedChartData = isolatedChartData
        self.nextMonthlyPayment = nextMonthlyPayment
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        balance = try container.decode(Double.self, forKey: .balance)
        interestRate = try container.decode(Double.self, forKey: .interestRate)
        monthlyPayment = try container.decode(Double.self, forKey: .monthlyPayment)
        startingBalance = try container.decodeIfPresent(Double.self, forKey: .startingBalance) ?? balance
        dueDate = try container.decode(Int.self, forKey: .dueDate)
        reminder = try container.decode(Bool.self, forKey: .reminder)
        payoffDate = try container.decodeIfPresent(Date.self, forKey: .payoffDate)
        isolatedChartData = try container.decodeIfPresent([ChartPoint].self, forKey: .isolatedChartData) ?? []
        nextMonthlyPayment = try container.decodeIfPresent(Double.self, forKey: .nextMonthlyPayment)
    }
}
