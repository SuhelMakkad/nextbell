package com.suhel.nextbell_platform

import android.app.*
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.*
import androidx.core.app.NotificationCompat

class AlarmService : Service() {
    private val store by lazy { AlarmStore(this) }
    private var stopObserving: (() -> Unit)? = null
    private var displayed = emptyList<String>()

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null

    companion object {
        const val CHANNEL = "nextbell_alarms"
    }

    override fun onBind(intent: Intent?) = null

    override fun onCreate() {
        super.onCreate()
        val channel = NotificationChannel(CHANNEL, "Alarms", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Meeting and task alarms you enable in Nextbell"
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }

        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        stopObserving = store.observeActive { refresh() }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        refresh()
        return START_NOT_STICKY
    }

    private fun refresh() {
        val alarms = store.ringing()
        if (alarms.isEmpty()) {
            // Silence immediately, without waiting for another service start or onDestroy.
            displayed = emptyList()
            stopRinging()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return
        }

        val ids = alarms.map { it.id }
        if (ids == displayed) return

        val notification = notification(alarms)
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(7310, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(7310, notification)
        }

        if (displayed.isEmpty()) startRinging()
        displayed = ids
    }

    private fun notification(alarms: List<NativeAlarm>): Notification {
        val alarm = alarms.first()
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val screen = PendingIntent.getActivity(this, 0,
            Intent(this, AlarmActivity::class.java)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP), flags)

        fun action(name: String, ids: List<String> = listOf(alarm.id)): PendingIntent {
            val intent = Intent(this, AlarmReceiver::class.java).setAction(name)
                .setData(Uri.parse("nextbell://$name/${ids.joinToString(",")}"))
                .putExtra("id", alarm.id)
                .putStringArrayListExtra("ids", ArrayList(ids))

            return PendingIntent.getBroadcast(this, 0, intent, flags)
        }

        val multiple = alarms.size > 1
        val subtitle = if (multiple) getString(R.string.nextbell_alarm_count, alarms.size) else alarm.subtitle
        val dismiss = if (multiple) R.string.nextbell_alarm_dismiss_one else R.string.nextbell_alarm_dismiss

        val builder = NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(android.R.drawable.ic_lock_idle_alarm).setContentTitle(alarm.title)
            .setContentText(subtitle).setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_MAX).setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            // Advancing through already ringing alarms shouldn't put a banner over the controls.
            .setOnlyAlertOnce(alarms.all { it.id in displayed })
            .setOngoing(true).setContentIntent(screen).setFullScreenIntent(screen, true)
            .addAction(0, "Snooze ${alarm.snoozeMinutes} min", action("snooze"))
            .addAction(0, getString(dismiss), action("dismiss"))

        if (multiple) {
            builder.addAction(0, getString(R.string.nextbell_alarm_dismiss_all), action("dismiss", alarms.map { it.id }))
        }

        return builder.build()
    }

    private fun startRinging() {
        wakeLock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "nextbell:alarm")
            .apply { acquire(10 * 60_000L) }

        val attributes = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()

        runCatching {
            val media = MediaPlayer()
            player = media
            media.setAudioAttributes(attributes)

            media.setDataSource(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))

            media.isLooping = true
            media.prepare()
            media.start()
        }.onFailure {
            player?.release()
            player = null
        }

        vibrator = if (Build.VERSION.SDK_INT >= 31) getSystemService(VibratorManager::class.java).defaultVibrator
            else @Suppress("DEPRECATION") (getSystemService(Context.VIBRATOR_SERVICE) as Vibrator)
        vibrator?.vibrate(VibrationEffect.createWaveform(longArrayOf(0, 500, 600, 500, 1200), 0), attributes)
    }

    private fun stopRinging() {
        player?.release()
        player = null

        vibrator?.cancel()
        vibrator = null

        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
    }

    override fun onDestroy() {
        stopObserving?.invoke()
        stopRinging()
        super.onDestroy()
    }
}
