package dev.local.pocket_ledger

import java.time.LocalDate

/** Calendar dates, not timestamps: changing timezone must not shift the agreed date. */
object LoanDetails {
    fun validate(direction: String, kind: String, status: String, person: String, dueDate: String, repaid: Boolean) {
        if (kind != "loan" || direction != "debit") {
            require(dueDate.isEmpty() && !repaid)
            return
        }
        if (status == "posted") {
            require(person.trim().isNotEmpty()) { "Borrower's name is required" }
            require(dueDate.isNotEmpty()) { "Expected repayment date is required" }
        }
        if (dueDate.isNotEmpty()) {
            require(Regex("[0-9]{4}-[0-9]{2}-[0-9]{2}").matches(dueDate))
            val parsed = LocalDate.parse(dueDate)
            require(parsed.year in 1900..2100)
        }
    }
}
