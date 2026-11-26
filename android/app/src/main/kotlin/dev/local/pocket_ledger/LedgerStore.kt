package dev.local.pocket_ledger

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.security.KeyStore
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

object LedgerRuntime {
    // Both Flutter calls and notification ingestion use this single writer.
    val executor = Executors.newSingleThreadExecutor()
    @Volatile var changed: (() -> Unit)? = null
}

class LedgerStore(private val context: Context) {
    val settings = context.getSharedPreferences("capture_settings", Context.MODE_PRIVATE)
    private val file = AtomicFile(File(context.noBackupFilesDir, "ledger.v1.enc"))
    private val alias = "pocket_ledger_aes_v1"

    private fun key(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        (store.getKey(alias, null) as? SecretKey)?.let { return it }
        // Missing keys on an existing ledger must never cause an empty overwrite.
        check(!file.baseFile.exists()) { "Ledger key unavailable" }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256).build())
        }.generateKey()
    }

    private fun read(): JSONObject {
        if (!file.baseFile.exists()) return JSONObject().put("version", 1)
            .put("entries", JSONArray()).put("events", JSONArray())
        val bytes = file.readFully()
        check(bytes.size >= 28)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        cipher.updateAAD("pocket-ledger:v1".toByteArray())
        return JSONObject(String(cipher.doFinal(bytes.copyOfRange(12, bytes.size)), Charsets.UTF_8))
            .also { check(it.getInt("version") == 1) }
    }

    private fun write(data: JSONObject) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        cipher.updateAAD("pocket-ledger:v1".toByteArray())
        val encrypted = cipher.iv + cipher.doFinal(data.toString().toByteArray(Charsets.UTF_8))
        val stream = file.startWrite()
        try {
            stream.write(encrypted)
            file.finishWrite(stream)
        } catch (e: Exception) {
            file.failWrite(stream)
            throw e
        }
    }

    fun entries(): List<JSONObject> {
        val entries = read().getJSONArray("entries")
        return (0 until entries.length()).map { entries.getJSONObject(it) }
    }

    fun accepts(source: String): Boolean = settings.getBoolean("consent", false) &&
        settings.getStringSet("sources", emptySet())!!.contains(source)

    /** Returns the new ID to prompt, or null for a replay / exact duplicate. */
    fun ingest(source: String, notificationKey: String, postedAt: Long, text: String): String? {
        if (!accepts(source)) return null
        val parsed = PaymentParser.parse(text, source) ?: return null
        val state = read()
        val events = state.getJSONArray("events")
        val eventHash = digest("$source|$notificationKey|$postedAt|${text.replace(Regex("\\s+"), " ").trim()}")
        if ((0 until events.length()).any { events.getString(it) == eventHash }) return null
        val entries = state.getJSONArray("entries")
        val existing = (0 until entries.length()).map { entries.getJSONObject(it) }
        val exact = existing.firstOrNull { DuplicateMatcher.exact(parsed, matchable(it)) }
        if (exact != null) {
            val observations = exact.getJSONArray("observations")
            if ((0 until observations.length()).none { observations.getString(it) == source }) observations.put(source)
            remember(state, eventHash)
            write(state)
            return null
        }
        check(entries.length() < 10_000) { "Starter ledger limit reached" }
        val possible = existing.firstOrNull {
            it.getString("status") != "ignored" && DuplicateMatcher.possible(parsed, postedAt, matchable(it))
        }
        val id = UUID.randomUUID().toString()
        entries.put(JSONObject().put("id", id).put("amount", parsed.amount)
            .put("currency", "INR").put("direction", parsed.direction).put("observedDirection", parsed.direction).put("kind", parsed.kind)
            .put("reference", parsed.reference ?: "").put("account", parsed.account ?: "")
            .put("hint", parsed.hint ?: "").put("person", "").put("source", source)
            .put("observations", JSONArray().put(source)).put("time", postedAt)
            .put("status", if (possible != null || parsed.needsReview) "review" else "posted")
            .put("duplicateOf", possible?.getString("id") ?: ""))
        remember(state, eventHash)
        write(state)
        return if (parsed.direction == "debit" || possible != null || parsed.needsReview) id else null
    }

    private fun remember(state: JSONObject, hash: String) {
        val events = state.getJSONArray("events")
        events.put(hash)
        while (events.length() > 5000) events.remove(0)
    }

    private fun matchable(entry: JSONObject) = MatchablePayment(entry.getString("id"), entry.getLong("amount"),
        entry.getString("direction"), entry.optString("reference").ifBlank { null },
        entry.optString("account").ifBlank { null }, entry.getLong("time"),
        entry.optString("observedDirection", entry.getString("direction")))

    fun addManual(amount: Long, direction: String, kind: String, person: String, dueDate: String = "", repaid: Boolean = false) {
        require(amount in 1..999999999999L && direction in listOf("debit", "credit"))
        validateKind(kind, direction)
        require(person.length <= 80)
        LoanDetails.validate(direction, kind, "posted", person, dueDate, repaid)
        val state = read()
        val entries = state.getJSONArray("entries")
        check(entries.length() < 10_000)
        entries.put(JSONObject().put("id", UUID.randomUUID().toString()).put("amount", amount)
            .put("currency", "INR").put("direction", direction).put("kind", kind)
            .put("reference", "").put("account", "").put("hint", "").put("person", person.trim())
            .put("source", "Manual entry").put("observations", JSONArray()).put("time", System.currentTimeMillis())
            .put("status", "posted").put("duplicateOf", "").put("dueDate", dueDate).put("repaid", repaid))
        write(state)
    }

    fun update(id: String, person: String, direction: String, kind: String, status: String, dueDate: String = "", repaid: Boolean = false) {
        require(person.length <= 80 && status in listOf("posted", "ignored"))
        require(direction in listOf("debit", "credit") || (status == "ignored" && direction == "unknown"))
        val state = read()
        val entries = state.getJSONArray("entries")
        val entry = (0 until entries.length()).map { entries.getJSONObject(it) }.first { it.getString("id") == id }
        if (direction == "unknown") require(kind == "unclassified") else validateKind(kind, direction)
        LoanDetails.validate(direction, kind, status, person, dueDate, repaid)
        if (!entry.has("observedDirection")) entry.put("observedDirection", entry.getString("direction"))
        entry.put("person", person.trim()).put("direction", direction).put("kind", kind).put("status", status)
            .put("dueDate", dueDate).put("repaid", repaid)
        write(state)
    }

    private fun validateKind(kind: String, direction: String) {
        require(kind in if (direction == "debit") listOf("expense", "transfer", "loan") else listOf("income", "transfer", "refund", "loan"))
    }

    fun wipe() {
        settings.edit().clear().commit()
        file.delete()
        KeyStore.getInstance("AndroidKeyStore").apply { load(null); deleteEntry(alias) }
    }
}
