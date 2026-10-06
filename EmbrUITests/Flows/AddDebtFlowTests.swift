//
//  AddDebtFlowTests.swift
//  EmbrUITests
//
//  Adding debts from an empty install.
//

import XCTest

final class AddDebtFlowTests: EmbrUITestCase {
    override var fixture: Fixture { .empty }

    private func openForm() {
        dashboard.addButton.tap()
        XCTAssertTrue(form.waitUntilShown())
    }

    func testAddForm_StartsBlankWithDefaults() {
        openForm()
        XCTAssertEqual(form.title.label, "Debt")
        XCTAssertEqual(form.nameField.value as? String, "Acme bank", "empty name shows its placeholder")
        XCTAssertEqual(form.currentBalanceField.value as? String, "0.00")
        XCTAssertEqual(form.startingBalanceField.value as? String, "0.00")
        XCTAssertEqual(form.paymentField.value as? String, "0.00")
        XCTAssertTrue(app.staticTexts["Monthly Payment:"].exists)
        XCTAssertTrue(form.schedulePicker.buttons["Monthly"].isSelected)
    }

    func testAddValidDebt_ShowsCardAndUpdatesSummary() {
        openForm()
        form.fill(name: "Test Card", balance: "5000", starting: "6000", payment: "200", rate: "12.5")
        form.save()

        let card = dashboard.card(named: "Test Card")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertEqual(dashboard.balance(of: card).label, "Balance $5,000.00")
        XCTAssertTrue(card.staticTexts["Interest Rate: 12.50%"].exists)
        XCTAssertFalse(dashboard.emptyState.exists)
        XCTAssertTrue(dashboard.totalBalance.label.contains("$5,000.00"), dashboard.totalBalance.label)
        XCTAssertEqual(dashboard.amountPaid.label, "$1,000.00 Paid so far!")
    }

    func testAddTwoDebts_BothListed() {
        openForm()
        form.fill(name: "Debt One", balance: "1000", starting: "1000", payment: "50", rate: "10")
        form.save()
        openForm()
        form.fill(name: "Debt Two", balance: "2000", starting: "2000", payment: "100", rate: "15")
        form.save()

        XCTAssertTrue(dashboard.totalBalance.waitForLabel("CONTAINS", "$3,000.00"), dashboard.totalBalance.label)
        XCTAssertTrue(dashboard.isListed(dashboard.card(named: "Debt One")))
        XCTAssertTrue(dashboard.isListed(dashboard.card(named: "Debt Two")))
    }

    func testCancel_LeavesEmptyState() {
        openForm()
        form.fill(name: "Unsaved Debt", balance: "1000")
        form.closeButton.tap()

        XCTAssertTrue(form.title.waitForNonExistence(timeout: 10))
        XCTAssertTrue(dashboard.emptyState.exists)
        XCTAssertEqual(dashboard.cards.count, 0)
    }

    func testEmptyName_SavedAsUnnamedDebt() {
        openForm()
        form.fill(balance: "1000", starting: "1000", payment: "50")
        form.save()

        let card = dashboard.card(named: "Unnamed Debt")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertEqual(dashboard.balance(of: card).label, "Balance $1,000.00")
    }

    func testDueDayAndQuarterlySchedule_AreSaved() {
        openForm()
        // Pick the due day and schedule before typing: with the keyboard up
        // (iPad), the first tap only dismisses it.
        form.dueDatePicker.tap()
        let day = app.buttons["20"]
        XCTAssertTrue(day.waitForExistence(timeout: 5), "due-day menu opened")
        day.tap()
        XCTAssertTrue(form.dueDatePicker.waitForLabel("BEGINSWITH", "20"), form.dueDatePicker.label)

        form.schedulePicker.buttons["Quarterly"].tap()
        XCTAssertTrue(form.schedulePicker.buttons["Quarterly"].isSelected)
        XCTAssertTrue(app.staticTexts["Quarterly Payment:"].waitForExistence(timeout: 5), "payment header follows the schedule")
        XCTAssertFalse(app.staticTexts["Monthly Payment:"].exists)

        form.fill(name: "Quarterly Loan", balance: "3000", starting: "3000", payment: "600")
        form.save()

        let card = dashboard.card(named: "Quarterly Loan")
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertEqual(card.staticTexts["debt-card-dueDay"].label, "Due Day: 20")
    }
}
