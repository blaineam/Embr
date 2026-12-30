//
//  DebtModel.swift
//  Embr
//
//  Created by Blaine Miller on 9/27/24.
//

import Foundation

enum PaymentSchedule: String, CaseIterable, Codable {
    case monthly = "Monthly"
    case biweekly = "Bi-weekly"
    case quarterly = "Quarterly"
    case annually = "Annually"
    
    var monthlyMultiplier: Double {
        switch self {
        case .monthly: return 1.0
        case .biweekly: return 26.0 / 12.0 // 26 bi-weekly periods per year / 12 months
        case .quarterly: return 1.0 / 3.0 // 4 quarters per year / 12 months
        case .annually: return 1.0 / 12.0 // 1 payment per year / 12 months
        }
    }
}

struct Debt: Codable, Identifiable {
    var id = UUID()
    var name: String = ""
    var balance: Double = 0
    var interestRate: Double = 0
    var monthlyPayment: Double = 0
    var dueDate: Int = 1
    var reminder: Bool = false
    var startingBalance: Double = 0
    var paymentSchedule: PaymentSchedule = .monthly
    var payoffDate: Date?
    var isolatedChartData: [ChartPoint] = []
    var nextMonthlyPayment: Double?
    /// Opt-in (default off): when a due date lapses, apply that month's
    /// interest and payment to `balance` automatically.
    var autoApplyPayments: Bool = false
    /// The most recent due date already accounted for in `balance` (by the
    /// user or by auto-apply). Auto-apply only replays due dates after it.
    var lastAutoAppliedDate: Date?
    /// When the debt was first saved. Debts from before 1.6.0 have none.
    var addedAt: Date?
    
    init() {
        
    }
    
    init(name: String = "", balance: Double = 0, interestRate: Double = 0, monthlyPayment: Double = 0, startingBalance: Double = 0, dueDate: Int = 1, reminder: Bool = false, paymentSchedule: PaymentSchedule = .monthly, payoffDate: Date? = nil, isolatedChartData: [ChartPoint] = [], nextMonthlyPayment: Double? = nil) {
        self.name = name
        self.balance = balance
        self.interestRate = interestRate
        self.monthlyPayment = monthlyPayment
        self.startingBalance = startingBalance
        self.dueDate = dueDate
        self.reminder = reminder
        self.paymentSchedule = paymentSchedule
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
        paymentSchedule = try container.decodeIfPresent(PaymentSchedule.self, forKey: .paymentSchedule) ?? .monthly
        payoffDate = try container.decodeIfPresent(Date.self, forKey: .payoffDate)
        isolatedChartData = try container.decodeIfPresent([ChartPoint].self, forKey: .isolatedChartData) ?? []
        nextMonthlyPayment = try container.decodeIfPresent(Double.self, forKey: .nextMonthlyPayment)
        autoApplyPayments = try container.decodeIfPresent(Bool.self, forKey: .autoApplyPayments) ?? false
        lastAutoAppliedDate = try container.decodeIfPresent(Date.self, forKey: .lastAutoAppliedDate)
        addedAt = try container.decodeIfPresent(Date.self, forKey: .addedAt)
    }
}
