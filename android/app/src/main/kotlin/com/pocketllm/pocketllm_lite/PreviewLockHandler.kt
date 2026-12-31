package com.pocketllm.pocketllm_lite

import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi

/** Runs a script in a page preview before the page's own, in every frame. */
class PreviewLockHandler(private val engine: FlutterEngine) : MethodChannel.MethodCallHandler {
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "lock") return result.notImplemented()
        val id = call.argument<Number>("webView")
        val script = call.argument<String>("script")
        val web = id?.let { WebViewFlutterAndroidExternalApi.getWebView(engine, it.toLong()) }
        if (web == null || script == null ||
            !WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)
        ) {
            return result.success(false)
        }
        WebViewCompat.addDocumentStartJavaScript(web, script, setOf("*"))
        result.success(true)
    }
}
