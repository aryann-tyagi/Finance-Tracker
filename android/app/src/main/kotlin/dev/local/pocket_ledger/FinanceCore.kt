package dev.local.pocket_ledger

import java.math.BigDecimal
import java.security.MessageDigest

data class ParsedPayment(
    val amount: Long,
    val direction: String,
    val reference: String?,
    val account: String?,
    val hint: String?,
    val kind: String,
    val needsReview: Boolean = false,
)

/** Conservative English/INR starter parser. Unknown formats never become ledger entries. */
object PaymentParser {
    private val amount = Regex("(?:₹\\s*|INR\\s*|Rs\\.?\\s*)([0-9][0-9,]*(?:\\.[0-9]{1,2})?)(?![0-9.])", RegexOption.IGNORE_CASE)
    private val unsafe = Regex("\\b(otp|one.time.password|verification.code|failed|failure|declined|pending|processing|requested|request|collect|due|scheduled|unsuccessful(?:ly)?|not.(?:completed|successful|paid|sent|received|debited|credited)|will.be|initiated|attempt|mandate)\\b", RegexOption.IGNORE_CASE)
    private const val moneyToken = "(?:₹\\s*|INR\\s*|Rs\\.?\\s*)[0-9][0-9,]*(?:\\.[0-9]{1,2})?"
    private val paymentWord = Regex("\\b(debited|credited|paid|sent|received)\\b", RegexOption.IGNORE_CASE)
    private val incoming = Regex("\\b(?:credited|received)\\b|\\b(?:paid|sent)(?:\\s+(?:to\\s+)?you\\b|\\s+$moneyToken\\s+to\\s+you\\b)", RegexOption.IGNORE_CASE)
    private val outgoing = Regex("\\bdebited\\b|\\byou(?:\\s+have|'ve)?\\s+(?:successfully\\s+)?(?:paid|sent)\\b|(?:^|[.!]\\s*|$moneyToken\\s+)(?:paid|sent)\\s+(?:$moneyToken\\s+)?to\\s+(?!you\\b)", RegexOption.IGNORE_CASE)
    private val adjustment = Regex("\\b(refund(?:ed)?|revers(?:ed|al))\\b", RegexOption.IGNORE_CASE)

    fun parse(input: String, source: String): ParsedPayment? {
        if (input.length > 8192) return null
        val text = input.replace(Regex("\\s+"), " ").trim()
        if (unsafe.containsMatchIn(text)) return null
        val isAdjustment = adjustment.containsMatchIn(text)
        // A trailing balance is not the transaction amount.
        val paymentText = text.split(Regex("\\b(?:(?:available|avl|avail|closing)\\.?\\s+)?balance\\b", RegexOption.IGNORE_CASE))[0]
        if (!paymentWord.containsMatchIn(paymentText)) return null
        val isDebit = outgoing.containsMatchIn(paymentText)
        val isCredit = incoming.containsMatchIn(paymentText)
        // Paid/sent alone says nothing about who received the money.
        val direction = if (isCredit && !isDebit) "credit" else if (isDebit && !isCredit) "debit" else "unknown"
        val amounts = amount.findAll(paymentText).map { it.groupValues[1] }.distinct().toList()
        if (amounts.size != 1) return null
        val raw = amounts.single()
        if (!Regex("(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+|[0-9]{1,2}(?:,[0-9]{2})*,[0-9]{3})(?:\\.[0-9]{1,2})?").matches(raw)) return null
        val minor = try { BigDecimal(raw.replace(",", "")).movePointRight(2).longValueExact() } catch (_: Exception) { return null }
        if (minor <= 0 || minor > 999999999999L) return null
        // Only UTR/RRN/explicit UPI reference IDs can match across source apps.
        val globalRef = Regex("\\b(?:UTR|RRN|UPI\\s+(?:ref(?:erence)?|txn|transaction)(?:\\s*(?:no|id))?)\\s*[:#.-]?\\s*([A-Za-z0-9]{8,32})\\b", RegexOption.IGNORE_CASE).find(text)
        val localRef = Regex("\\b(?:txn|transaction)(?:\\s*(?:no|id))?\\s*[:#.-]?\\s*([A-Za-z0-9]{8,32})\\b", RegexOption.IGNORE_CASE).find(text)
        val reference = globalRef?.let { "upi:${it.groupValues[1].uppercase()}" }
            ?: localRef?.let { "$source:${it.groupValues[1].uppercase()}" }
        val account = Regex("(?:a/c|account|acct)\\s*(?:no\\.?)?\\s*[:*xX.-]*([0-9]{4})\\b", RegexOption.IGNORE_CASE).find(text)?.groupValues?.get(1)
        val hint = Regex("\\b(?:to|from)\\s+([A-Za-z][A-Za-z .'-]{1,48}?)(?=\\s+(?:on|via|using|UTR|RRN|UPI|ref|txn|transaction)\\b|[.;]|$)", RegexOption.IGNORE_CASE).find(paymentText)?.groupValues?.get(1)?.trim()
        return ParsedPayment(minor, direction, reference, account, hint,
            when {
                direction == "unknown" -> "unclassified"
                isAdjustment && direction == "credit" -> "refund"
                direction == "debit" -> "expense"
                else -> "income"
            }, isAdjustment || direction == "unknown")
    }
}

data class MatchablePayment(
    val id: String,
    val amount: Long,
    val direction: String,
    val reference: String?,
    val account: String?,
    val time: Long,
    val observedDirection: String = direction,
)

object DuplicateMatcher {
    fun exact(a: ParsedPayment, b: MatchablePayment): Boolean =
        a.reference != null && a.reference == b.reference && a.amount == b.amount &&
            (a.direction == b.direction || a.direction == b.observedDirection) &&
            (a.account == null || b.account == null || a.account == b.account)

    // Similarity is only a review flag. It never silently removes a second payment.
    fun possible(a: ParsedPayment, time: Long, b: MatchablePayment): Boolean =
        a.amount == b.amount && (a.direction == b.direction || a.direction == "unknown" || b.direction == "unknown") &&
            kotlin.math.abs(time - b.time) <= 120_000 &&
            (a.account == null || b.account == null || a.account == b.account) &&
            (a.reference == null || b.reference == null || a.reference == b.reference)
}

fun digest(value: String): String = MessageDigest.getInstance("SHA-256")
    .digest(value.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
