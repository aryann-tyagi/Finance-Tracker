package dev.local.pocket_ledger

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var promptId: String? = null
    private var changeCallback: (() -> Unit)? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        promptId = intent?.getStringExtra("entryId")
        Reminders.createChannel(this)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        promptId = intent.getStringExtra("entryId")
        channel?.invokeMethod("changed", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.local.pocket_ledger/ledger")
        changeCallback = { runOnUiThread { channel?.invokeMethod("changed", null) } }
        LedgerRuntime.changed = changeCallback
        channel!!.setMethodCallHandler { call, result ->
            when (call.method) {
                "takePrompt" -> { result.success(promptId); promptId = null }
                "openAccess" -> {
                    if (!LedgerStore(this).settings.getBoolean("consent", false)) {
                        result.error("CONSENT_REQUIRED", "Read and accept the notification disclosure first.", null)
                    } else {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                }
                "requestReminders" -> {
                    Reminders.createChannel(this)
                    if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 11)
                    } else {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                    }
                    result.success(null)
                }
                else -> LedgerRuntime.executor.execute {
                    try {
                        val value = handle(call)
                        runOnUiThread { result.success(value) }
                    } catch (_: Exception) {
                        runOnUiThread { result.error("LEDGER_ERROR", "Could not complete this action. Your saved data has not been reset. Check the inputs or try again.", null) }
                    }
                }
            }
        }
    }

    private fun handle(call: MethodCall): Any? {
        val store = LedgerStore(applicationContext)
        when (call.method) {
            "snapshot" -> {
                val component = ComponentName(this, PaymentListener::class.java)
                val enabled = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
                    ?.split(':')?.any { ComponentName.unflattenFromString(it) == component } ?: false
                return mapOf("entries" to store.entries().map { jsonMap(it) },
                    "sources" to store.settings.getStringSet("sources", emptySet())!!.toList(),
                    "consent" to store.settings.getBoolean("consent", false),
                    "captureError" to store.settings.getBoolean("captureError", false),
                    "listenerEnabled" to enabled, "notificationsEnabled" to Reminders.enabled(this))
            }
            "apps" -> return packageManager.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                .filter { it.activityInfo.packageName != packageName }
                .map { mapOf("package" to it.activityInfo.packageName, "name" to it.loadLabel(packageManager).toString()) }
                .distinctBy { it["package"] }.sortedBy { it["name"]?.lowercase() }
            "settings" -> {
                val sources = call.argument<List<String>>("sources") ?: emptyList()
                require(sources.size <= 100 && sources.all { Regex("[a-zA-Z0-9_.]+").matches(it) })
                store.settings.edit().putBoolean("consent", call.argument<Boolean>("consent") == true)
                    .putStringSet("sources", sources.toSet()).commit()
            }
            "add" -> store.addManual(call.argument<Number>("amount")!!.toLong(), call.argument<String>("direction")!!,
                call.argument<String>("kind")!!, call.argument<String>("person") ?: "",
                call.argument<String>("dueDate") ?: "", call.argument<Boolean>("repaid") == true)
            "update" -> {
                val id = call.argument<String>("id")!!
                store.update(id, call.argument<String>("person") ?: "", call.argument<String>("direction")!!,
                    call.argument<String>("kind")!!, call.argument<String>("status")!!,
                    call.argument<String>("dueDate") ?: "", call.argument<Boolean>("repaid") == true)
                Reminders.cancel(this, id)
            }
            "wipe" -> {
                store.wipe()
                getSystemService(android.app.NotificationManager::class.java).cancelAll()
            }
            "acknowledgeError" -> store.settings.edit().putBoolean("captureError", false).commit()
            else -> throw IllegalArgumentException("Unsupported method")
        }
        return null
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        channel?.invokeMethod("changed", null)
    }

    override fun onDestroy() {
        if (LedgerRuntime.changed === changeCallback) LedgerRuntime.changed = null
        channel?.setMethodCallHandler(null)
        channel = null
        super.onDestroy()
    }

    private fun jsonMap(obj: JSONObject): Map<String, Any?> = obj.keys().asSequence().associateWith { key ->
        when (val value = obj.get(key)) {
            JSONObject.NULL -> null
            is JSONArray -> (0 until value.length()).map { value.get(it) }
            else -> value
        }
    }
}
