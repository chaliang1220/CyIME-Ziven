package com.kingzcheung.xime.ui.settings

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/** 设置首页由 Flutter add-to-app 模块承载；子页暂跳回原生设置，输入法保持原生化。 */
class FlutterSettingsActivity : FlutterActivity() {
    private var bridge: FlutterSettingsBridge? = null
    private var removingTask = false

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
        bridge?.notifyOverviewChanged()
    }

    override fun onDestroy() {
        bridge?.dispose()
        bridge = null
        super.onDestroy()
    }
}
