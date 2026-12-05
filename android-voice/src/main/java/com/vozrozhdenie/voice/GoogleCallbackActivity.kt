package com.vozrozhdenie.voice

import android.app.Activity
import android.content.Intent
import android.os.Bundle

class GoogleCallbackActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent?.data
        if (intent?.action == Intent.ACTION_VIEW && uri?.scheme == "vozrozhdenie" &&
            uri.host == "auth" && uri.path == "/callback") {
            val code = uri.getQueryParameter("code")
            val result = when {
                !code.isNullOrBlank() && code.length <= 2048 -> "code:$code"
                uri.getQueryParameter("error") != null -> "error"
                else -> ""
            }
            if (result.isNotEmpty()) {
                getSharedPreferences("oauth_callback", MODE_PRIVATE).edit()
                    .putString("result", result).commit()
                packageManager.getLaunchIntentForPackage(packageName)?.let { launch ->
                    launch.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                    startActivity(launch)
                }
            }
        }
        finish()
    }
}
