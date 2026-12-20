package com.suhel.nextbell_platform

import android.app.Notification
import android.content.Context
import android.content.Intent
import android.graphics.Rect
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.ScrollView
import androidx.core.view.descendants
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.Robolectric
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class NextbellPlatformPluginTest {
    private lateinit var context: Context
    @Before fun prepare() {
        context = RuntimeEnvironment.getApplication()
        context.createDeviceProtectedStorageContext().getSharedPreferences("nextbell_alarms", Context.MODE_PRIVATE).edit().clear().commit()
    }
    private fun alarm(id: String = "future") = NativeAlarm(id, "event", "Meeting", "Soon",
        System.currentTimeMillis() + 600_000, 5, listOf("shared-calendar"), null, false)
    @Test fun schedulesAndActionsSurviveStoreRecreation() {
        val first = AlarmStore(context)
        first.schedule(alarm())
        first.activate("future")

        val restored = AlarmStore(context)
        assertEquals("Meeting", restored.get("future")?.title)
        assertEquals(listOf("shared-calendar"), restored.get("future")?.sourceIds)
        assertEquals("fired", restored.actions().single().kind)
        restored.acknowledge(restored.actions().map { it.id })
        assertTrue(AlarmStore(context).actions().isEmpty())
    }
    @Test fun snoozeReplacesOnlyCurrentAlarmAndRetainsNextReminder() {
        val store = AlarmStore(context); store.schedule(alarm("first")); store.schedule(alarm("second"))
        store.activate("first")
        store.snooze("first")
        assertNull(store.get("first")); assertNotNull(store.get("second"))
        assertEquals("first", store.all().single { it.parentId != null }.parentId)
        assertEquals("snooze", store.actions().last().kind)
        assertEquals(2, store.all().size)
    }
    @Test fun dismissDoesNotRemoveSubsequentReminder() {
        val store = AlarmStore(context); store.schedule(alarm("first")); store.schedule(alarm("second"))
        store.activate("first")
        store.dismiss(listOf("first"))
        assertEquals(listOf("second"), store.all().map { it.id })
        assertEquals("dismiss", store.actions().last().kind)
    }
    @Test fun expiredAlarmCannotCreateBacklog() {
        val store = AlarmStore(context)
        try { store.schedule(alarm().copy(fireAtMillis = 1)); fail("Expired alarm accepted") }
        catch (error: FlutterError) { assertEquals("expired", error.code) }
        assertTrue(store.all().isEmpty())
    }

    private fun AlarmActivity.tap(label: String) {
        val content = findViewById<ViewGroup>(android.R.id.content)
        content.descendants.filterIsInstance<Button>().single { it.text == label }.performClick()
        shadowOf(Looper.getMainLooper()).idle()
    }

    @Test
    @Config(qualifiers = "w320dp-h560dp-port-mdpi")
    fun longReminderScrollsWithoutMovingOrClippingAlarmButtons() {
        val store = AlarmStore(context)
        store.schedule(alarm("first").copy(title = "Quarterly planning meeting\n".repeat(20)))
        store.schedule(alarm("second"))

        store.activate("first")
        store.activate("second")

        val screen = Robolectric.buildActivity(AlarmActivity::class.java).setup().get()
        val content = screen.findViewById<ViewGroup>(android.R.id.content)
        fun exact(size: Int) = View.MeasureSpec.makeMeasureSpec(size, View.MeasureSpec.EXACTLY)

        content.measure(exact(320), exact(560))
        content.layout(0, 0, 320, 560)

        val buttons = content.descendants.filterIsInstance<Button>().toList()
        fun bounds() = buttons.associate { button ->
            val rect = Rect(0, 0, button.width, button.height)
            content.offsetDescendantRectToMyCoords(button, rect)
            button.text.toString() to rect
        }

        val before = bounds()
        val snooze = before.getValue("Snooze for 5 min")
        val dismiss = before.getValue("Dismiss this alarm")

        assertTrue(snooze.height() >= 80 && dismiss.height() >= 80)
        assertTrue(dismiss.top - snooze.bottom >= 16)
        assertTrue(before.getValue("Dismiss all").bottom < snooze.top)
        assertTrue(before.values.all { Rect(0, 0, 320, 560).contains(it) })

        val details = content.descendants.filterIsInstance<ScrollView>().single()
        details.scrollTo(0, 200)
        assertTrue(details.scrollY > 0)
        assertEquals(before, bounds())

        screen.tap("Snooze for 5 min")
        assertEquals(listOf("second"), store.active())
        assertEquals("first", store.all().single { it.parentId != null }.parentId)
    }

    @Test fun fullScreenDismissIgnoresStaleIntentAndStopsServiceImmediately() {
        val store = AlarmStore(context)
        store.schedule(alarm("now"))
        store.schedule(alarm("later"))

        store.activate("now")
        val service = Robolectric.buildService(AlarmService::class.java).create()
        service.get().onStartCommand(null, 0, 1)

        val stale = Intent(context, AlarmActivity::class.java).putExtra("id", "later")
        val screen = Robolectric.buildActivity(AlarmActivity::class.java, stale).setup()
        screen.get().tap("Dismiss")

        assertTrue(screen.get().isFinishing)
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        assertTrue(shadowOf(service.get()).isForegroundStopped)

        assertTrue(store.active().isEmpty())
        assertNotNull(store.get("later"))
        service.destroy()
    }

    @Test fun overlappingAlarmsAdvanceTheScreenAndNotificationTogether() {
        val store = AlarmStore(context)
        store.schedule(alarm("first"))
        store.schedule(alarm("second").copy(title = "Another meeting"))

        store.activate("first")
        val service = Robolectric.buildService(AlarmService::class.java).create()
        service.get().onStartCommand(null, 0, 1)

        val screen = Robolectric.buildActivity(AlarmActivity::class.java).setup().get()
        AlarmStore(context).activate("second")
        val arrival = shadowOf(service.get()).lastForegroundNotification
        assertEquals(0, arrival.flags and Notification.FLAG_ONLY_ALERT_ONCE)

        screen.tap("Dismiss this alarm")

        assertFalse(screen.isFinishing)
        assertEquals(listOf("second"), store.active())
        val notification = shadowOf(service.get()).lastForegroundNotification

        assertEquals("Another meeting", notification.extras.getString(Notification.EXTRA_TITLE))
        assertTrue(notification.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0)
        notification.actions.last().actionIntent.send()
        shadowOf(Looper.getMainLooper()).idle()

        assertTrue(screen.isFinishing)
        assertTrue(shadowOf(service.get()).isStoppedBySelf)
        service.destroy()
    }

    @Test fun dismissAllLeavesFutureSchedulesAndIgnoresRepeatedDelivery() {
        val store = AlarmStore(context)
        val time = System.currentTimeMillis() + 60_000
        for (id in listOf("a", "b", "future")) store.schedule(alarm(id).copy(fireAtMillis = time))

        assertTrue(store.activate("a"))
        assertTrue(store.activate("b"))
        assertFalse(store.activate("a"))

        val screen = Robolectric.buildActivity(AlarmActivity::class.java).setup().get()
        screen.tap("Dismiss all")
        store.dismiss(listOf("a", "b"))

        assertTrue(screen.isFinishing)
        assertEquals(listOf("future"), store.all().map { it.id })
        assertEquals(listOf("a", "b"), store.actions().filter { it.kind == "dismiss" }.map { it.alarmId })
    }

    @Test fun snoozingOneOfTwoActiveAlarmsKeepsOtherRinging() {
        val store = AlarmStore(context)
        store.schedule(alarm("a"))
        store.schedule(alarm("b"))

        store.activate("a")
        store.activate("b")
        store.snooze("a")

        assertEquals(listOf("b"), store.active())
        assertEquals("a", store.all().single { it.parentId != null }.parentId)
    }
}
