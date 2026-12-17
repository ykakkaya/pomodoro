package com.ykakkaya.novapomodoro

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews

/**
 * Home-screen widget showing the running pomodoro phase.
 *
 * The app pushes every state change through [save] + [refreshAll]; the state is
 * kept in SharedPreferences so the widget can redraw after the app process is
 * gone. While a phase runs, a native Chronometer counts down on its own, and an
 * alarm at the phase end swaps it for the "complete" message so the widget
 * never shows a negative time.
 */
class CountdownWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = buildViews(context)
        ids.forEach { manager.updateAppWidget(it, views) }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) refreshAll(context)
    }

    companion object {
        private const val PREFS = "nova_live_countdown"
        private const val ACTION_REFRESH = "com.ykakkaya.novapomodoro.COUNTDOWN_REFRESH"

        /** Persists the latest timer state sent from Dart. */
        fun save(context: Context, args: Map<*, *>) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().apply {
                clear()
                putBoolean("present", true)
                putString("phaseLabel", args["phaseLabel"] as? String)
                putString("statusLabel", args["statusLabel"] as? String)
                putString("finishedLabel", args["finishedLabel"] as? String)
                putString("taskTitle", args["taskTitle"] as? String)
                putBoolean("running", args["running"] as? Boolean ?: false)
                putLong("endsAtMs", (args["endsAtMs"] as? Number)?.toLong() ?: 0L)
                putInt("remainingSeconds", (args["remainingSeconds"] as? Number)?.toInt() ?: 0)
                putInt("accentArgb", (args["accentArgb"] as? Number)?.toInt() ?: DEFAULT_ACCENT)
                apply()
            }
        }

        /** Redraws every placed widget and (re)arms the phase-end refresh. */
        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, CountdownWidgetProvider::class.java),
            )
            scheduleEndRefresh(context, armed = ids.isNotEmpty())
            if (ids.isEmpty()) return
            val views = buildViews(context)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private const val DEFAULT_ACCENT = 0xFF4F378A.toInt()

        private fun buildViews(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.countdown_widget)

            views.setOnClickPendingIntent(R.id.widget_root, openAppIntent(context))
            if (!prefs.getBoolean("present", false)) return views

            val accent = prefs.getInt("accentArgb", DEFAULT_ACCENT)
            views.setTextColor(R.id.widget_phase, readableOnDark(accent))
            views.setTextViewText(R.id.widget_phase, prefs.getString("phaseLabel", ""))

            val task = prefs.getString("taskTitle", null)
            val running = prefs.getBoolean("running", false)
            val endsAt = prefs.getLong("endsAtMs", 0L)
            val leftMs = endsAt - System.currentTimeMillis()

            if (running && leftMs > 0) {
                // Chronometer bases are on the elapsed-realtime clock.
                val base = SystemClock.elapsedRealtime() + leftMs
                views.setChronometer(R.id.widget_chrono, base, null, true)
                views.setChronometerCountDown(R.id.widget_chrono, true)
                views.setViewVisibility(R.id.widget_chrono, View.VISIBLE)
                views.setViewVisibility(R.id.widget_time, View.GONE)
                views.setTextViewText(R.id.widget_subtitle, task ?: "")
            } else {
                views.setChronometer(R.id.widget_chrono, SystemClock.elapsedRealtime(), null, false)
                views.setViewVisibility(R.id.widget_chrono, View.GONE)
                views.setViewVisibility(R.id.widget_time, View.VISIBLE)
                if (running) {
                    // Ran out while the app wasn't around to start the next phase.
                    views.setTextViewText(R.id.widget_time, "00:00")
                    views.setTextViewText(R.id.widget_subtitle, prefs.getString("finishedLabel", ""))
                } else {
                    val remaining = prefs.getInt("remainingSeconds", 0)
                    views.setTextViewText(
                        R.id.widget_time,
                        String.format("%02d:%02d", remaining / 60, remaining % 60),
                    )
                    val status = prefs.getString("statusLabel", "") ?: ""
                    views.setTextViewText(
                        R.id.widget_subtitle,
                        if (task != null) "$status · $task" else status,
                    )
                }
            }
            return views
        }

        /** Lightens dark accents so the phase label stays legible on the dark card. */
        private fun readableOnDark(argb: Int): Int {
            val mix = 0.45f
            fun lift(c: Int) = (c + (255 - c) * mix).toInt().coerceIn(0, 255)
            return Color.rgb(lift(Color.red(argb)), lift(Color.green(argb)), lift(Color.blue(argb)))
        }

        private fun openAppIntent(context: Context): PendingIntent {
            val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            launch.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            return PendingIntent.getActivity(
                context,
                0,
                launch,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }

        /**
         * Arms a one-shot alarm for the phase end so the widget switches to the
         * "complete" state instead of counting into negative time. Uses the
         * non-wakeup RTC clock: if the screen is off, it is delivered as soon as
         * the device is next in use, which is when the widget can be seen.
         */
        private fun scheduleEndRefresh(context: Context, armed: Boolean) {
            val alarms = context.getSystemService(AlarmManager::class.java) ?: return
            val intent = Intent(context, CountdownWidgetProvider::class.java).setAction(ACTION_REFRESH)
            val pending = PendingIntent.getBroadcast(
                context,
                0,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            alarms.cancel(pending)
            if (!armed) return

            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val endsAt = prefs.getLong("endsAtMs", 0L)
            if (!prefs.getBoolean("running", false) || endsAt <= System.currentTimeMillis()) return

            val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
            try {
                if (exact) {
                    alarms.setExact(AlarmManager.RTC, endsAt, pending)
                } else {
                    alarms.set(AlarmManager.RTC, endsAt, pending)
                }
            } catch (_: SecurityException) {
                alarms.set(AlarmManager.RTC, endsAt, pending)
            }
        }
    }
}
