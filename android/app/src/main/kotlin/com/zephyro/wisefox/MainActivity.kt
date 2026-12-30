package com.zephyro.wisefox

import android.os.Bundle
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Ends the LaunchTheme's splash (Theme.SplashScreen on Android 12+)
        // and switches to its postSplashScreenTheme. Must run before
        // super.onCreate.
        installSplashScreen()
        super.onCreate(savedInstanceState)
    }
}
