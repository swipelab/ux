package io.swipelab.ux.screen

import android.content.Context
import android.os.Build
import androidx.annotation.ChecksSdkIntAtLeast
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.swipelab.ux.NativePlugin
import io.swipelab.ux.declaresService

/// `ux/screen_sources` on Android, where a capture is consent-driven: the
/// system surface both asks and chooses, so nothing is enumerated and the
/// channel answers whether a share can run — the OS floor and the app's
/// opt-in — and serves the [ScreenShareService] bracket. The iOS counterpart
/// is `ScreenSourcesPlugin+iOS.swift`, which brackets ReplayKit's in-app
/// recorder.
class ScreenSourcesPlugin : NativePlugin {
    private var channel: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "ux/screen_sources").also {
            it.setMethodCallHandler { call, result -> handle(context, call, result) }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        if (shares(binding.applicationContext)) {
            ScreenShareService.stop(binding.applicationContext)
        }
        channel?.setMethodCallHandler(null)
        channel = null
    }

    private fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "available" -> result.success(shares(context))
            "startShare" -> startShare(context, call, result)
            "stopShare" -> {
                if (shares(context)) {
                    ScreenShareService.stop(context)
                }
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /// Android 10 and newer, in an app that declares [ScreenShareService].
    @ChecksSdkIntAtLeast(api = Build.VERSION_CODES.Q)
    private fun shares(context: Context): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            declaresService(context, ScreenShareService::class.java)

    private fun startShare(context: Context, call: MethodCall, result: MethodChannel.Result) {
        if (!shares(context)) {
            return result.error(
                "unsupported",
                "Android 10 or newer, under ux: enable_media_projection: true",
                null,
            )
        }
        ScreenShareService.start(
            context,
            call.argument<String>("notificationTitle"),
            call.argument<String>("notificationText"),
        ) { failure ->
            if (failure == null) result.success(null)
            else result.error(failure.code, failure.message, null)
        }
    }
}
