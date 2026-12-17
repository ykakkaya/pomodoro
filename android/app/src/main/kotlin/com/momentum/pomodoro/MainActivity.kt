package com.ykakkaya.novapomodoro

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Timer state from Dart, mirrored onto the home-screen widget.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nova/live_countdown")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    (call.arguments as? Map<*, *>)?.let {
                        CountdownWidgetProvider.save(applicationContext, it)
                        CountdownWidgetProvider.refreshAll(applicationContext)
                    }
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
