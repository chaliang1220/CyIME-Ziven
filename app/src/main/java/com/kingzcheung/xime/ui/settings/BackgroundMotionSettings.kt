package com.kingzcheung.xime.ui.settings

import com.kingzcheung.xime.ui.theme.BackgroundMotionTransform

/**
 * 示意图的动作幅度是键盘上的 3 倍（放大到 1.36、左右各移 18%）。键盘上的 12% 放到一张小卡片里只差几个像素，
 * 放大、缩小、平移、轮换四张看起来一模一样（用户 11-09）。只改示意图，键盘上不变。
 */
private const val PREVIEW_AMPLITUDE = 3f

internal fun previewMotion(pose: BackgroundMotionTransform, amplitude: Float = PREVIEW_AMPLITUDE): BackgroundMotionTransform =
    BackgroundMotionTransform(1f + (pose.scale - 1f) * amplitude, pose.shiftX * amplitude, pose.shiftY * amplitude,
        fadeTo = pose.fadeTo?.let { previewMotion(it, amplitude) }, fadeAlpha = pose.fadeAlpha)
