package dev.local.pocket_ledger

import org.junit.Assert.*
import org.junit.Test

class LoanDetailsTest {
    @Test fun acceptsCalendarDateAndPastDueLoan() {
        LoanDetails.validate("debit", "loan", "posted", "Asha", "2026-12-01", false)
        LoanDetails.validate("debit", "loan", "posted", "Asha", "2024-02-29", true)
    }
    @Test fun refusesMissingBorrowerOrDateAndInvalidDates() {
        for ((person, date) in listOf(" " to "2026-12-01", "Asha" to "", "Asha" to "2026-02-30",
            "Asha" to "2026-2-01", "Asha" to "2026-12-01T00:00:00Z")) {
            assertThrows(Exception::class.java) { LoanDetails.validate("debit", "loan", "posted", person, date, false) }
        }
    }
    @Test fun rejectsLoanMetadataOnOrdinaryOrIncomingEntries() {
        assertThrows(IllegalArgumentException::class.java) { LoanDetails.validate("credit", "loan", "posted", "Asha", "2026-12-01", false) }
        assertThrows(IllegalArgumentException::class.java) { LoanDetails.validate("debit", "expense", "posted", "Asha", "", true) }
        LoanDetails.validate("credit", "loan", "posted", "Asha", "", false)
    }
    @Test fun permitsExcludingLegacyLoanWithoutDate() {
        LoanDetails.validate("debit", "loan", "ignored", "", "", false)
    }
}
