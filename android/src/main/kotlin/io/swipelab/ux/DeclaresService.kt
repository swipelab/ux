package io.swipelab.ux

import android.app.Service
import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/// Whether the app's merged manifest declares [service]. ux's
/// `mediaProjection` services merge in only under the app's
/// `ux: enable_media_projection: true`.
internal fun declaresService(context: Context, service: Class<out Service>): Boolean =
    try {
        context.packageManager.getServiceInfo(ComponentName(context, service), 0)
        true
    } catch (e: PackageManager.NameNotFoundException) {
        false
    }
