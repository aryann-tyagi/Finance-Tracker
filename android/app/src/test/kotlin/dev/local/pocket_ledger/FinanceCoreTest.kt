package dev.local.pocket_ledger

import org.junit.Assert.*
import org.junit.Test

class FinanceCoreTest {
    private fun parse(text: String) = PaymentParser.parse(text, "bank.example")

    @Test fun parsesDebitWithoutUsingBalance() {
        val payment = parse("INR 1,250.50 debited from a/c XX1234 to Asha. UTR 123456789012. Avl balance INR 9,999.00")!!
        assertEquals(125050L, payment.amount)
        assertEquals("debit", payment.direction)
        assertEquals("upi:123456789012", payment.reference)
        assertEquals("1234", payment.account)
    }
    @Test fun parsesCreditsAndIndianGrouping() {
        assertEquals(12345678L, parse("Rs. 1,23,456.78 credited to account XX1234")!!.amount)
        assertEquals("credit", parse("Received ₹500 from Asha")!!.direction)
    }
    @Test fun ignoresNonPaymentsAndAmbiguity() {
        for (text in listOf("OTP 123456 for INR 500", "Payment of INR 500 failed", "INR 500 sent pending confirmation",
            "Collect request for INR 500", "Pay INR 500", "Balance INR 500", "INR 100 paid and INR 200 paid",
            "INR 1.005 paid", "INR 0 paid", "INR 5,00 paid",
            "INR 100 will be debited", "INR 500 payment initiated", "INR 100 paid unsuccessfully")) {
            assertNull(text, parse(text))
        }
    }
    @Test fun refundsNeedReview() {
        val payment = parse("Refund INR 200 credited to your account")!!
        assertEquals("refund", payment.kind)
        assertTrue(payment.needsReview)
    }
    @Test fun reliableReferenceMergesAcrossApps() {
        val a = parse("You paid INR 500 UTR 123456789012")!!
        val b = MatchablePayment("id", 50000, "debit", "upi:123456789012", null, 1000)
        assertTrue(DuplicateMatcher.exact(a, b))
        assertFalse(DuplicateMatcher.exact(a, b.copy(amount = 10000)))
        assertFalse(DuplicateMatcher.exact(a, b.copy(direction = "credit", observedDirection = "credit")))
    }
    @Test fun equalPaymentsWithoutReferencesAreReviewOnly() {
        val a = parse("₹500 paid to Asha")!!
        val b = MatchablePayment("id", 50000, "debit", null, null, 1000)
        assertFalse(DuplicateMatcher.exact(a, b))
        assertTrue(DuplicateMatcher.possible(a, 2000, b))
        assertFalse(DuplicateMatcher.possible(a, 122000, b))
    }
    @Test fun differentReferencesOrAccountsKeepPaymentsSeparate() {
        val a = parse("You paid ₹500 from a/c XX1234 UTR 123456789012")!!
        val b = MatchablePayment("id", 50000, "debit", "upi:999999999999", "1234", 1000)
        assertFalse(DuplicateMatcher.possible(a, 2000, b))
        assertFalse(DuplicateMatcher.exact(a, b.copy(reference = a.reference, account = "5678")))
    }
    @Test fun genericTransactionIdsAreSourceScoped() {
        val a = parse("INR 500 sent transaction id ABCD12345678")!!
        val b = PaymentParser.parse("INR 500 sent transaction id ABCD12345678", "upi.example")!!
        assertNotEquals(a.reference, b.reference)
    }

    @Test fun googlePayPaidYouIsIncoming() {
        for (text in listOf("xyz paid you ₹500", "XYZ paid you ₹ 500.25", "Asha sent you INR 1,000",
            "Asha paid INR 500 to you", "₹500 sent to you by Asha", "Payment received\nAsha paid you Rs. 500")) {
            val payment = parse(text)!!
            assertEquals(text, "credit", payment.direction)
            assertEquals(text, "income", payment.kind)
            assertFalse(text, payment.needsReview)
        }
    }

    @Test fun paymentsExplicitlySentByUserAreOutgoing() {
        for (text in listOf("You paid ₹500 to Asha", "You sent INR 500", "You have paid Rs. 500",
            "₹500 paid to Asha", "Sent ₹500 to Asha", "INR 500 debited from a/c XX1234")) {
            val payment = parse(text)!!
            assertEquals(text, "debit", payment.direction)
            assertEquals(text, "expense", payment.kind)
        }
    }

    @Test fun unclearOrConflictingDirectionRequiresReview() {
        for (text in listOf("INR 500 paid", "Asha paid INR 500", "INR 500 debited and credited", "You paid ₹500. Asha paid you ₹500")) {
            val payment = parse(text)!!
            assertEquals(text, "unknown", payment.direction)
            assertEquals(text, "unclassified", payment.kind)
            assertTrue(text, payment.needsReview)
        }
    }

    @Test fun aRepeatObservationStillMatchesAfterUserCorrectsDirection() {
        val corrected = MatchablePayment("id", 50000, "credit", "upi:123456789012", null, 1000, "debit")
        assertTrue(DuplicateMatcher.exact(parse("You paid INR 500 UTR 123456789012")!!, corrected))
        assertTrue(DuplicateMatcher.exact(parse("Asha paid you INR 500 UTR 123456789012")!!, corrected))
    }
}
