package com.kingzcheung.xime

import android.app.Application
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class)
class ImageShareActivityTest {
    private val image = Uri.parse("content://gallery/images/123")
    private fun send() = Intent(Intent.ACTION_SEND).setType("image/jpeg")

    @Test fun acceptsStreamAndClipData() {
        assertEquals(image, ImageShareActivity.sharedImage(send().putExtra(Intent.EXTRA_STREAM, image)))
        assertEquals(image, ImageShareActivity.sharedImage(send().apply { clipData = ClipData.newRawUri("pic", image) }))
    }

    @Test fun neverSendsMultipleImagesOrFiles() {
        val multiple = ClipData.newRawUri("pic", image).apply { addItem(ClipData.Item(image)) }
        assertNull(ImageShareActivity.sharedImage(send().apply { clipData = multiple }))
        assertNull(ImageShareActivity.sharedImage(send().setAction(Intent.ACTION_SEND_MULTIPLE).putExtra(Intent.EXTRA_STREAM, image)))
        assertNull(ImageShareActivity.sharedImage(send().setType("text/plain").putExtra(Intent.EXTRA_STREAM, image)))
        assertNull(ImageShareActivity.sharedImage(send().putExtra(Intent.EXTRA_STREAM, Uri.parse("file:///private.png"))))
        assertNull(ImageShareActivity.sharedImage(send()))
    }
}
