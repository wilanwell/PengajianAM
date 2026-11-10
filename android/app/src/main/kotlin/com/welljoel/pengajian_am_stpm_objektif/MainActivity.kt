package com.welljoel.pengajian_am_stpm_objektif

import android.os.Bundle
import androidx.activity.enableEdgeToEdge
import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity is a ComponentActivity, so it can use AndroidX
// enableEdgeToEdge(): the app draws behind the system bars on every Android
// version (enforced from Android 15), as Play Console recommends. The Dart side
// keeps both bars transparent (AppTheme.overlayOnPrimary / overlayOnLight).
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
    }
}
