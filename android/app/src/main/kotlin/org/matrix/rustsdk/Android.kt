// SPDX-License-Identifier: AGPL-3.0-or-later
package org.matrix.rustsdk

import android.content.Context

/**
 * Starts the Rust Matrix library on Android. The library looks for this
 * exact name; without it, it can't check a server's certificate.
 */
object Android {
    private var ready = false

    @JvmStatic
    external fun init(context: Context)

    @Synchronized
    fun start(context: Context) {
        if (ready) return
        System.loadLibrary("matrix_sdk_ffi")
        init(context.applicationContext)
        ready = true
    }
}
