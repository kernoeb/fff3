package com.kernoeb.fff3.system

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.ShortcutManager
import android.os.Bundle
import android.util.Log
import com.kernoeb.fff3.ble.ControlTarget

/**
 * Shortcuts and automation apps must start an activity. This one shows nothing: it hands the
 * command to [SystemActionReceiver] and closes at once. It is exported, so any app can start it
 * with any extras: only the extras the action needs are copied, and bad ones drop the command.
 */
class ShortcutActivity : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val source = intent
        if (source != null && savedInstanceState == null) {
            // Reading extras unparcels them, which throws on a crafted bundle.
            try {
                forward(source)
            } catch (e: RuntimeException) {
                Log.w(TAG, "Ignored a bad intent", e)
            }
        }
        finish()
    }

    private fun forward(source: Intent) {
        val shortcutId = source.getStringExtra(EXTRA_SHORTCUT_ID)
        val forward: Intent
        val knownShortcut: Boolean
        when (source.action) {
            SystemActionReceiver.ACTION_POWER -> {
                // "On" must not fall through to toggle, which could switch the strips off.
                val power = when (val value = source.getStringExtra(SystemActionReceiver.EXTRA_POWER)?.trim()?.lowercase()) {
                    SystemActionReceiver.POWER_ON, SystemActionReceiver.POWER_OFF -> value
                    else -> SystemActionReceiver.POWER_TOGGLE
                }
                val rawTarget = source.getStringExtra(SystemActionReceiver.EXTRA_TARGET)?.trim()
                // Saved addresses are in capitals: a lowercase one would match no strip and reach them all.
                val target = when (val decoded = ControlTarget.decode(rawTarget)) {
                    is ControlTarget.Device -> ControlTarget.Device(decoded.address.uppercase())
                    else -> decoded
                }
                // A target that does not parse would fall back to every strip: refuse it instead.
                if (rawTarget != null && target == null) {
                    Log.w(TAG, "Ignored power command with a bad target")
                    return
                }
                forward = SystemActionReceiver.powerIntent(this, power, target)
                knownShortcut = shortcutId in STATIC_SHORTCUT_IDS
            }
            SystemActionReceiver.ACTION_FAVOURITE -> {
                val favouriteId = source.getStringExtra(SystemActionReceiver.EXTRA_FAVOURITE_ID) ?: return
                forward = SystemActionReceiver.favouriteIntent(this, favouriteId)
                knownShortcut = shortcutId == AppShortcuts.shortcutId(favouriteId)
            }
            else -> return
        }
        SystemActionReceiver.sendNow(this, forward)
        // Only report shortcuts fff3 publishes, so other apps cannot skew the launcher's ranking.
        if (knownShortcut && shortcutId != null) {
            getSystemService(ShortcutManager::class.java)?.reportShortcutUsed(shortcutId)
        }
    }

    companion object {
        private const val TAG = "fff3-shortcut"
        const val EXTRA_SHORTCUT_ID = "com.kernoeb.fff3.extra.SHORTCUT_ID"

        /** The ids in `res/xml/shortcuts.xml`. */
        private val STATIC_SHORTCUT_IDS = setOf("all_on", "all_off")

        fun favouriteIntent(context: Context, favouriteId: String, shortcutId: String): Intent =
            Intent(context, ShortcutActivity::class.java)
                .setAction(SystemActionReceiver.ACTION_FAVOURITE)
                .putExtra(SystemActionReceiver.EXTRA_FAVOURITE_ID, favouriteId)
                .putExtra(EXTRA_SHORTCUT_ID, shortcutId)
    }
}
