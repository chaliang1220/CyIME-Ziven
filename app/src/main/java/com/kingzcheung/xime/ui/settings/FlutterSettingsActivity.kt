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
    private var pendingDocumentsPick: ((List<Uri>) -> Unit)? = null
    private var pendingImagePick: ((Uri?) -> Unit)? = null
    private var pendingScanCode: ((String?) -> Unit)? = null

    fun pickCreateDocument(
        fileName: String,
        mimeType: String = "application/json",
        onPicked: (Uri?) -> Unit,
    ) {
        pendingDocumentPick = onPicked
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mimeType)
            .putExtra(Intent.EXTRA_TITLE, fileName)
        startActivityForResult(intent, REQUEST_CREATE_DOCUMENT)
    }

    fun pickOpenDocument(
        mimeType: String = "*/*",
        onPicked: (Uri?) -> Unit,
    ) {
        pendingDocumentPick = onPicked
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mimeType)
        startActivityForResult(intent, REQUEST_OPEN_DOCUMENT)
    }

    fun pickOpenDocumentTree(onPicked: (Uri?) -> Unit) {
        pendingDocumentPick = onPicked
        startActivityForResult(
            Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
            REQUEST_OPEN_DOCUMENT_TREE,
        )
    }

    fun pickOpenDocuments(
        mimeType: String = "*/*",
        onPicked: (List<Uri>) -> Unit,
    ) {
        pendingDocumentsPick = onPicked
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(mimeType)
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
        startActivityForResult(intent, REQUEST_OPEN_DOCUMENTS)
    }

    fun pickImage(onPicked: (Uri?) -> Unit) {
        pendingImagePick = onPicked
        val intent = Intent(Intent.ACTION_GET_CONTENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType("image/*")
        startActivityForResult(intent, REQUEST_PICK_IMAGE)
    }

    fun scanPairingCode(onResult: (String?) -> Unit) {
        pendingScanCode = onResult
        startActivityForResult(
            Intent(this, PairingScanActivity::class.java),
            REQUEST_SCAN_PAIRING,
        )
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQUEST_CREATE_DOCUMENT, REQUEST_OPEN_DOCUMENT, REQUEST_OPEN_DOCUMENT_TREE -> {
                val callback = pendingDocumentPick
                pendingDocumentPick = null
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                callback?.invoke(uri)
            }
            REQUEST_OPEN_DOCUMENTS -> {
                val callback = pendingDocumentsPick
                pendingDocumentsPick = null
                val uris = if (resultCode == Activity.RESULT_OK) {
                    val clip = data?.clipData
                    when {
                        clip != null -> (0 until clip.itemCount).mapNotNull { clip.getItemAt(it).uri }
                        data?.data != null -> listOf(data.data!!)
                        else -> emptyList()
                    }
                } else emptyList()
                callback?.invoke(uris)
            }
            REQUEST_PICK_IMAGE -> {
                val callback = pendingImagePick
                pendingImagePick = null
                val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
                callback?.invoke(uri)
            }
            REQUEST_SCAN_PAIRING -> {
                val callback = pendingScanCode
                pendingScanCode = null
                val code = if (resultCode == Activity.RESULT_OK) {
                    data?.getStringExtra(PairingScanActivity.EXTRA_CODE)
                } else null
                callback?.invoke(code)
            }
        }
    }

    override fun finish() {
        if (!removingTask) {
            removingTask = true
            finishAndRemoveTask()
            return
        }
        super.finish()
    }

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        SettingsRefreshRate.apply(this)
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
        pendingDocumentsPick = null
        pendingImagePick = null
        pendingScanCode = null
        super.onDestroy()
    }

    private companion object {
        const val REQUEST_CREATE_DOCUMENT = 4201
        const val REQUEST_OPEN_DOCUMENT = 4202
        const val REQUEST_PICK_IMAGE = 4203
        const val REQUEST_OPEN_DOCUMENTS = 4205
        const val REQUEST_OPEN_DOCUMENT_TREE = 4206
        const val REQUEST_SCAN_PAIRING = 4204
    }
}
