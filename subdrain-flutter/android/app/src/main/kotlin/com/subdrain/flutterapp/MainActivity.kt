package com.subdrain.flutterapp

import android.content.ClipData
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "subdrain/apk")
            .setMethodCallHandler { call, result ->
                if (call.method != "share") {
                    result.notImplemented()
                } else if (!applicationInfo.splitSourceDirs.isNullOrEmpty()) {
                    result.error("split_install", "분할 설치된 앱입니다. 공유하려면 단일 APK 버전을 설치해 주세요.", null)
                } else {
                    val uri = Uri.parse("content://${packageName}.apk/${ApkProvider.FILE_NAME}")
                    val send = Intent(Intent.ACTION_SEND).apply {
                        type = ApkProvider.MIME_TYPE
                        putExtra(Intent.EXTRA_STREAM, uri)
                        clipData = ClipData.newRawUri(ApkProvider.FILE_NAME, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    try {
                        startActivity(Intent.createChooser(send, "APK 파일 공유"))
                        result.success(null)
                    } catch (e: android.content.ActivityNotFoundException) {
                        result.error("no_receiver", "APK를 공유할 앱을 찾지 못했어요.", null)
                    }
                }
            }
    }
}
