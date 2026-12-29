package dz.alsafa.app

import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

class MainActivity : FlutterActivity() {
    private val channel = "dz.alsafa.app/background"
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            when (call.method) {
                "startService" -> {
                    getSharedPreferences("alsafa", Context.MODE_PRIVATE).edit().putBoolean("persistent_enabled", true).apply()
                    val i = Intent(this, PrayerForegroundService::class.java)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(i) else startService(i)
                    result.success(true)
                }
                "stopService" -> { getSharedPreferences("alsafa", Context.MODE_PRIVATE).edit().putBoolean("persistent_enabled", false).apply(); stopService(Intent(this, PrayerForegroundService::class.java)); result.success(true) }
                "scheduleAlarms" -> {
                    val list = call.argument<List<Map<String, Any>>>("alarms") ?: emptyList()
                    val prefs = getSharedPreferences("alsafa", Context.MODE_PRIVATE)
                    prefs.edit().putString("alarms", JSONArray(list.map { JSONObject(it) }).toString()).apply()
                    PrayerScheduler.schedule(this, list)
                    result.success(true)
                }
                "testNotification" -> { PrayerForegroundService.showTest(this); result.success(true) }
                "openExactAlarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName")))
                    } else startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(true)
                }
                "openAppSettings" -> {
                    startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}

object PrayerScheduler {
    fun schedule(context: Context, alarms: List<Map<String, Any>>) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarms.forEachIndexed { index, item ->
            val time = (item["time"] as? Number)?.toLong() ?: return@forEachIndexed
            val name = item["name"] as? String ?: "الصلاة"
            val intent = Intent(context, PrayerAlarmReceiver::class.java).apply {
                putExtra("prayer_name", name)
                putExtra("alarm_id", index + 100)
            }
            val pending = android.app.PendingIntent.getBroadcast(
                context, index + 100, intent,
                android.app.PendingIntent.FLAG_UPDATE_CURRENT or android.app.PendingIntent.FLAG_IMMUTABLE
            )
            if (time <= System.currentTimeMillis()) return@forEachIndexed
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !manager.canScheduleExactAlarms()) {
                    manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending)
                } else {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending)
                }
            } catch (_: SecurityException) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, time, pending)
            }
        }
    }

    fun rescheduleSaved(context: Context) {
        val raw = context.getSharedPreferences("alsafa", Context.MODE_PRIVATE).getString("alarms", "[]") ?: "[]"
        val arr = JSONArray(raw)
        val list = mutableListOf<Map<String, Any>>()
        for (i in 0 until arr.length()) {
            val o = arr.optJSONObject(i) ?: continue
            list.add(mapOf("name" to o.optString("name"), "time" to o.optLong("time")))
        }
        schedule(context, list)
    }
}
