package com.subdrain.flutterapp

import android.content.ContentProvider
import android.content.ContentValues
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.OpenableColumns
import java.io.File
import java.io.FileNotFoundException

class ApkProvider : ContentProvider() {
    companion object {
        const val FILE_NAME = "Subdrain.apk"
        const val MIME_TYPE = "application/vnd.android.package-archive"
    }

    override fun onCreate() = true

    private fun installedApk(uri: Uri): File {
        val info = requireNotNull(context).applicationInfo
        if (uri.path != "/$FILE_NAME" || !info.splitSourceDirs.isNullOrEmpty()) {
            throw FileNotFoundException()
        }
        return File(info.sourceDir)
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor {
        if (mode != "r") throw FileNotFoundException("Read only")
        return ParcelFileDescriptor.open(installedApk(uri), ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun query(uri: Uri, projection: Array<out String>?, selection: String?,
                       selectionArgs: Array<out String>?, sortOrder: String?): Cursor {
        val apk = installedApk(uri)
        val supported = arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE)
        val columns = projection?.filter { it in supported }?.toTypedArray() ?: supported
        return MatrixCursor(columns).apply {
            addRow(columns.map { if (it == OpenableColumns.SIZE) apk.length() else FILE_NAME })
        }
    }

    override fun getType(uri: Uri) = if (uri.path == "/$FILE_NAME") MIME_TYPE else null
    override fun insert(uri: Uri, values: ContentValues?): Uri = throw UnsupportedOperationException()
    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException()
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException()
}
