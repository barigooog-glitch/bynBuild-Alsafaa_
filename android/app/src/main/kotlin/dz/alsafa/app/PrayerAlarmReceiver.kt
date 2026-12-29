package dz.alsafa.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import androidx.core.app.NotificationCompat

class PrayerAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val prayer = intent.getStringExtra("prayer_name") ?: "الصلاة"
        val prefs = context.getSharedPreferences("alsafa", Context.MODE_PRIVATE)
        val key = "played_${prayer}_${java.text.SimpleDateFormat("yyyyMMdd", java.util.Locale.US).format(java.util.Date())}"
        if (prefs.getBoolean(key, false)) return
        prefs.edit().putBoolean(key, true).apply()
        val channelId = "alsafa_adhan"
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(NotificationChannel(channelId, "تنبيهات الأذان", NotificationManager.IMPORTANCE_HIGH))
        }
        nm.notify(prayer.hashCode(), NotificationCompat.Builder(context, channelId)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle("حان الآن وقت صلاة $prayer")
            .setContentText("الصفى الإسلامي")
            .setPriority(NotificationCompat.PRIORITY_HIGH).setAutoCancel(true).build())
        // التشغيل الكامل يحتاج ملف adhan.mp3 مضافاً إلى res/raw/adhan.mp3.
        // لا يتم تشغيل صوت افتراضي أو صامت لتجنب ادعاء توفر ملف غير موجود.
        try {
            val id = context.resources.getIdentifier("adhan", "raw", context.packageName)
            if (id != 0) {
                val player = MediaPlayer.create(context, id)
                player?.setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
                player?.setOnCompletionListener { it.release() }
                player?.start()
            }
        } catch (_: Exception) { }
    }
}
