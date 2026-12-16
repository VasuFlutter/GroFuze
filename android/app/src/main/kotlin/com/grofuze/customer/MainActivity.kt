package com.grofuze.customer

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.grofuze.customer/web_client_id"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getWebClientId") {
                val webClientId = resources.getString(
                    resources.getIdentifier("default_web_client_id", "string", packageName)
                )
                result.success(webClientId)
            } else {
                result.notImplemented()
            }
        }
    }
}

