package dz.alsafa.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            PrayerScheduler.rescheduleSaved(context)
            val enabled = context.getSharedPreferences("alsafa", Context.MODE_PRIVATE)
                .getBoolean("persistent_enabled", false)
            if (enabled) {
                val service = Intent(context, PrayerForegroundService::class.java)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(service)
                else context.startService(service)
            }
        }
    }
}
