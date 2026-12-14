package com.kikite.kikite

import android.os.ParcelFileDescriptor
import androidx.annotation.Keep
import java.io.BufferedReader
import java.io.InputStreamReader
import kotlin.system.exitProcess

/**
 * Shizuku UserService that runs under the shell/root UID and installs an APK
 * streamed over a [ParcelFileDescriptor] via `pm install -r -S <size>`.
 *
 * Streaming via stdin avoids needing filesystem access to Kikite's private
 * cache directory on Android 11+.
 */
@Keep
class ShizukuInstallerService @Keep constructor() : IShizukuInstallerService.Stub() {
    @Keep
    override fun destroy() {
        exitProcess(0)
    }

    @Keep
    override fun installFromFd(pfd: ParcelFileDescriptor?, sizeBytes: Long): String {
        if (pfd == null || sizeBytes <= 0L) {
            return "ERR:Invalid APK descriptor or size"
        }
        return try {
            val process = ProcessBuilder(
                "pm",
                "install",
                "-r",
                "-S",
                sizeBytes.toString(),
            )
                .redirectErrorStream(true)
                .start()

            ParcelFileDescriptor.AutoCloseInputStream(pfd).use { input ->
                process.outputStream.use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val read = input.read(buffer)
                        if (read <= 0) break
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            }

            val output = BufferedReader(InputStreamReader(process.inputStream)).use {
                it.readText().trim()
            }
            val code = process.waitFor()
            if (code == 0 && output.contains("Success", ignoreCase = true)) {
                "OK"
            } else {
                "ERR:${output.ifEmpty { "pm install exited with code $code" }}"
            }
        } catch (e: Throwable) {
            "ERR:${e.message ?: e.javaClass.simpleName}"
        }
    }
}
