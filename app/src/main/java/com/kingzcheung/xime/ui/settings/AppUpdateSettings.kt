package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.update.AppRelease
import com.kingzcheung.xime.update.AppUpdateState


/** 设置首页要提示的新版本：查到了、正在下或已下好但还没装。 */
internal fun pendingUpdate(state: AppUpdateState): AppRelease? = when (state) {
    is AppUpdateState.Available -> state.release
    is AppUpdateState.Downloading -> state.release
    is AppUpdateState.ReadyToInstall -> state.release
    else -> null
}
