package com.kingzcheung.xime.ui.settings


/** 「清理」按钮出不出：能清、而且有东西可清（大于 0 B）；正在清的那行留着转圈。 */
internal fun storageClearShown(clearable: Boolean, sizeBytes: Long, cleaning: Boolean): Boolean =
    clearable && (sizeBytes > 0 || cleaning)
