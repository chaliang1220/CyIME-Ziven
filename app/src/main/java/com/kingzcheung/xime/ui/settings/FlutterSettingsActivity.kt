package com.kingzcheung.xime.ui.settings

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/** 设置首页由 Flutter add-to-app 模块承载；子页暂跳回原生设置，输入法保持原生化。 */
class FlutterSettingsActivity : FlutterActivity() {
    private var bridge: FlutterSettingsBridge? = null
    private var removingTask = false
    private var pendingDocumentPick: ((Uri?) -> Unit)? = null

    fun pickCreateDocument(fileName: String, onPicked: (Uri?) -> Unit) {
        pendingDocumentPick = onPicked
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("application/json")
            .putExtra(Intent.EXTRA_TITLE, fileName)
        startActivityForResult(intent, REQUEST_CREATE_DOCUMENT)
    }

    fun pickOpenDocument(onPicked: (Uri?) -> Unit) {
        pendingDocumentPick = onPicked
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("*/*")
        startActivityForResult(intent, REQUEST_OPEN_DOCUMENT)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_CREATE_DOCUMENT && requestCode != REQUEST_OPEN_DOCUMENT) return
        val callback = pendingDocumentPick
        pendingDocumentPick = null
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        callback?.invoke(uri)
    }

    override fun finish() {
        if (!removingTask) {
            removingTask = true
            finishAndRemoveTask()
            return
        }
        super.finish()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bridge = FlutterSettingsBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onResume() {
        super.onResume()
        bridge?.onResume()
    }

    override fun onDestroy() {
        bridge?.dispose()
        bridge = null
        pendingDocumentPick = null
        super.onDestroy()
    }

    private companion object {
        const val REQUEST_CREATE_DOCUMENT = 4201
        const val REQUEST_OPEN_DOCUMENT = 4202
    }
}
