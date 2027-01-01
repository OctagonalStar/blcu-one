package io.github.octagonalstar.blcuone

import android.content.ComponentName
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "io.github.octagonalstar.blcuone/launcher_icon",
        ).setMethodCallHandler { call, result ->
            if (call.method == "setIconStyle") {
                val style = call.argument<String>("style") ?: "primary"
                applyLauncherIcon(style)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun applyLauncherIcon(style: String) {
        val pm = packageManager
        val primary = ComponentName(packageName, "$packageName.IconPrimary")
        val alternate = ComponentName(packageName, "$packageName.IconAlternate")
        val selected = if (style == "alternate") alternate else primary
        val other = if (style == "alternate") primary else alternate
        pm.setComponentEnabledSetting(
            selected,
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP,
        )
        pm.setComponentEnabledSetting(
            other,
            PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP,
        )
    }
}
