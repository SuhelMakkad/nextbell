package com.suhel.nextbell_platform

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.UUID

/** Durable native schedules/actions are usable before Flutter starts. */
internal class AlarmStore(private val context: Context) {
    private val prefs = context.createDeviceProtectedStorageContext().getSharedPreferences("nextbell_alarms", Context.MODE_PRIVATE)
    private val manager = context.getSystemService(AlarmManager::class.java)
    companion object { val lock = Any() }
    private fun json(a: NativeAlarm) = JSONObject().put("id", a.id).put("entryId", a.entryId)
        .put("title", a.title).put("subtitle", a.subtitle).put("fireAt", a.fireAtMillis)
        .put("snooze", a.snoozeMinutes).put("sources", JSONArray(a.sourceIds)).put("parent", a.parentId)
    private fun decode(j: JSONObject): NativeAlarm {
        val ids = j.getJSONArray("sources")
        return NativeAlarm(j.getString("id"), j.getString("entryId"), j.getString("title"), j.getString("subtitle"),
            j.getLong("fireAt"), j.getLong("snooze"), (0 until ids.length()).map { ids.getString(it) },
            if (j.isNull("parent")) null else j.getString("parent"), false)
    }
    fun all(): List<NativeAlarm> = synchronized(lock) {
        prefs.all.filterKeys { it.startsWith("alarm:") }.values.mapNotNull { value ->
            runCatching { decode(JSONObject(value as String)) }.getOrNull()
        }
    }
    fun get(id: String): NativeAlarm? = synchronized(lock) {
        val value = prefs.getString("alarm:$id", null) ?: return null
        runCatching { decode(JSONObject(value)) }.getOrNull()
    }

    fun ringing(): List<NativeAlarm> = synchronized(lock) {
        active().mapNotNull(::get)
    }

    // Activities and the service share one process. Keep the listener strongly
    // referenced until its owner stops observing, including across new intents.
    fun observeActive(onChange: () -> Unit): () -> Unit {
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == "active") onChange()
        }

        prefs.registerOnSharedPreferenceChangeListener(listener)
        return { prefs.unregisterOnSharedPreferenceChangeListener(listener) }
    }

    private fun intent(a: NativeAlarm) = PendingIntent.getBroadcast(context, 0,
        Intent(context, AlarmReceiver::class.java).setAction("ring").setData(Uri.parse("nextbell://alarm/${a.id}"))
            .putExtra("id", a.id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    fun canSchedule() = Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()
    fun schedule(a: NativeAlarm) = synchronized(lock) {
        if (prefs.contains("handled:${a.id}")) throw FlutterError("handled", "This reminder was already handled.")
        if (!canSchedule()) throw FlutterError("permission", "Allow alarms and reminders in device settings.")
        if (a.fireAtMillis <= System.currentTimeMillis()) throw FlutterError("expired", "This alarm time has already passed.")
        val show = PendingIntent.getActivity(context, 0,
            Intent(context, AlarmActivity::class.java).setData(Uri.parse("nextbell://show/${a.id}")).putExtra("id", a.id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        // Persist before scheduling; a process death is recoverable at boot/resume.
        val previous = prefs.getString("alarm:${a.id}", null)
        prefs.edit().putString("alarm:${a.id}", json(a).toString()).commit()
        try { manager.setAlarmClock(AlarmManager.AlarmClockInfo(a.fireAtMillis, show), intent(a)) }
        catch (e: Exception) {
            if (previous == null) prefs.edit().remove("alarm:${a.id}").commit()
            else prefs.edit().putString("alarm:${a.id}", previous).commit()
            if (e is IllegalStateException && (e.message?.contains("alarms", ignoreCase = true) == true)) {
                throw FlutterError("capacity", "The device alarm limit has been reached.")
            }
            throw e
        }
    }
    fun cancel(ids: List<String>) = synchronized(lock) {
        remove(ids.mapNotNull(::get))
    }

    private fun remove(alarms: List<NativeAlarm>, action: String? = null) {
        if (alarms.isEmpty()) return

        val removed = alarms.map { it.id }.toSet()
        val remaining = active().filterNot { it in removed }
        val edit = prefs.edit()

        if (action != null) record(edit, alarms.map { it.parentId ?: it.id }, action)
        removed.forEach { edit.remove("alarm:$it") }

        // Commit once, so a racing broadcast cannot see a half-dismissed group.
        // This also stops playback before canceling a large batch of OS schedules.
        edit.putString("active", JSONArray(remaining).toString()).commit()
        alarms.forEach { manager.cancel(intent(it)) }
    }

    fun restore(afterBoot: Boolean = false) = synchronized(lock) {
        val now = System.currentTimeMillis()
        val active = active().toSet()
        val alarms = all()

        remove(alarms.filter { it.fireAtMillis <= now && (afterBoot || it.id !in active) }, "expired")
        alarms.filter { it.fireAtMillis > now }.forEach { runCatching { schedule(it) } }
    }

    fun active(): List<String> = synchronized(lock) {
        val array = JSONArray(prefs.getString("active", "[]"))
        (0 until array.length()).map { array.getString(it) }
    }

    fun activate(id: String): Boolean = synchronized(lock) {
        val active = active()
        if (id in active || get(id) == null) return false

        val edit = prefs.edit()
        record(edit, listOf(id), "fired")
        edit.putString("active", JSONArray(active + id).toString()).commit()
        true
    }

    private fun record(edit: SharedPreferences.Editor, ids: List<String>, kind: String) {
        val now = System.currentTimeMillis()
        val array = JSONArray(prefs.getString("actions", "[]"))

        for (id in ids) {
            edit.putLong("handled:$id", now)
            array.put(JSONObject().put("id", UUID.randomUUID().toString())
                .put("alarmId", id).put("kind", kind).put("at", now))
        }

        edit.putString("actions", array.toString())
    }

    fun actions(): List<NativeAlarmAction> = synchronized(lock) {
        val a = JSONArray(prefs.getString("actions", "[]"))
        (0 until a.length()).map { val j = a.getJSONObject(it)
            NativeAlarmAction(j.getString("id"), j.getString("alarmId"), j.getString("kind"), j.getLong("at")) }
    }
    fun acknowledge(ids: List<String>) = synchronized(lock) {
        val a = JSONArray(prefs.getString("actions", "[]")); val next = JSONArray()
        (0 until a.length()).forEach { if (!ids.contains(a.getJSONObject(it).getString("id"))) next.put(a.getJSONObject(it)) }
        prefs.edit().putString("actions", next.toString()).commit()
    }
    fun dismiss(ids: List<String>) = synchronized(lock) {
        // Only acknowledge the alarms the user saw, even for a delayed notification tap.
        remove(ringing().filter { it.id in ids }, "dismiss")
    }

    fun snooze(id: String) = synchronized(lock) {
        val alarm = ringing().firstOrNull { it.id == id } ?: return@synchronized
        val parent = alarm.parentId ?: id

        // A failed schedule must leave the current reminder actionable.
        schedule(alarm.copy(
            id = UUID.randomUUID().toString(),
            parentId = parent,
            subtitle = "Snoozed reminder",
            fireAtMillis = System.currentTimeMillis() + alarm.snoozeMinutes * 60_000,
        ))

        remove(listOf(alarm), "snooze")
    }
}
