package com.droplomart.spicy_admin

import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // "new_orders" চ্যানেল: নিজস্ব শব্দ + কম্পন + স্ক্রিনে ভেসে উঠবে
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val sound = Uri.parse("android.resource://$packageName/raw/new_order")
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            val channel = NotificationChannel(
                "new_orders", "New orders", NotificationManager.IMPORTANCE_HIGH
            )
            channel.setSound(sound, attrs)
            channel.enableVibration(true)
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(channel)
        }
    }
}
