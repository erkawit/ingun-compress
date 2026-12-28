package com.ingun.compress

import android.Manifest
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val work = Executors.newSingleThreadExecutor()
    private val ui = Handler(Looper.getMainLooper())
    private var channel: MethodChannel? = null
    private var waiting: (() -> Unit)? = null
    private var picking: MethodChannel.Result? = null
    private var askedBefore = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Copies of chosen files from last time, some of them unlocked.
        if (savedInstanceState == null) cacheDir.listFiles()?.forEach { it.deleteRecursively() }
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ingun/system").apply {
            setMethodCallHandler { call, result ->
                fun run(f: () -> Any?) = work.execute {
                    val r = runCatching(f)
                    ui.post { r.fold(result::success) { result.error("io", it.message, null) } }
                }
                when (call.method) {
                    "opened" -> {
                        val i = intent
                        intent = Intent()
                        run { receive(i) }
                    }
                    "mayBrowse" -> result.success(mayBrowse())
                    "askToBrowse" -> try {
                        askToBrowse()
                        result.success(null)
                    } catch (e: ActivityNotFoundException) {
                        result.error("io", e.message, null)
                    }
                    "places" -> run { places() }
                    "pick" -> pick(call.argument<Boolean>("many")!!, call.argument<Boolean>("pictures")!!, result)
                    "mayWrite" -> result.success(mayWrite())
                    "pickTree" -> choose(Intent(Intent.ACTION_OPEN_DOCUMENT_TREE), TREE, result)
                    "announce" -> run {
                        announce(File(call.arguments as String))
                        null // Flutter cannot carry Kotlin's Unit, and the app would close.
                    }
                    "publish" -> {
                        val from = File(call.argument<String>("path")!!)
                        val to = call.argument<String>("to")
                        if (to != null) run { publishTo(from, Uri.parse(to)) } else withPermission { run { publish(from) } }
                    }
                    "hasExplorer" -> result.success(packageManager.getLaunchIntentForPackage(EXPLORER) != null)
                    "showInExplorer" -> try {
                        showInExplorer(call.arguments as String)
                        result.success(null)
                    } catch (e: ActivityNotFoundException) {
                        result.error("io", e.message, null)
                    }
                    "install" -> work.execute {
                        val r = runCatching { install(File(call.argument<String>("path")!!), result) }
                        r.onFailure { ui.post { result.error("io", it.message, null) } }
                    }
                    "defaults" -> run { (call.arguments as List<*>).associate { (it as String) to opener(it).first } }
                    "setDefaults" -> try {
                        (call.arguments as List<*>).firstOrNull()?.let { choose(it as String) }
                        result.success(null)
                    } catch (e: ActivityNotFoundException) {
                        result.error("io", e.message, null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        work.execute {
            val r = runCatching { receive(intent) }.getOrDefault(emptyList())
            if (r.isNotEmpty()) ui.post { channel?.invokeMethod("opened", r) }
        }
    }

    /** Hands a new version of this app to the system, which checks that the same key signed it. Answers once the system has taken over. */
    private fun install(apk: File, result: MethodChannel.Result) {
        val installer = packageManager.packageInstaller
        val params = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
            setAppPackageName(packageName)
            setSize(apk.length())
            // Only works when this app also installed the current version; the system asks otherwise.
            if (Build.VERSION.SDK_INT >= 31) setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
        }
        val id = installer.createSession(params)
        val action = "$packageName.INSTALL.$id"
        var answered = false
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context, i: Intent) {
                val status = i.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
                val asks = status == PackageInstaller.STATUS_PENDING_USER_ACTION
                var ok = status == PackageInstaller.STATUS_SUCCESS || status == PackageInstaller.STATUS_FAILURE_ABORTED
                if (asks) {
                    @Suppress("DEPRECATION")
                    val confirm = i.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                    ok = confirm != null && runCatching { startActivity(confirm) }.isSuccess
                } else {
                    applicationContext.unregisterReceiver(this)
                }
                if (answered) return
                answered = true
                if (ok) result.success(null) else result.error("io", i.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE), null)
            }
        }
        val filter = IntentFilter(action)
        if (Build.VERSION.SDK_INT >= 33) {
            applicationContext.registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("UnspecifiedRegisterReceiverFlag")
            applicationContext.registerReceiver(receiver, filter)
        }
        try {
            installer.openSession(id).use { s ->
                s.openWrite("app", 0, apk.length()).use { to ->
                    apk.inputStream().use { it.copyTo(to) }
                    s.fsync(to)
                }
                // The system fills in its answer, so this one has to be changeable. It names this app, so no other gets it.
                val flags = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0
                s.commit(PendingIntent.getBroadcast(this, id, Intent(action).setPackage(packageName), flags).intentSender)
            }
        } catch (e: Exception) {
            applicationContext.unregisterReceiver(receiver)
            runCatching { installer.abandonSession(id) }
            throw e
        }
    }

    /** What another app would send to open such a file. Nothing is behind the address, and [copy] leaves it out. */
    private fun sample(ext: String): Intent {
        val usual = mapOf("zip" to "application/zip", "7z" to "application/x-7z-compressed", "rar" to "application/vnd.rar")
        val mime = MimeTypeMap.getSingleton().getMimeTypeFromExtension(ext) ?: usual[ext] ?: "application/octet-stream"
        return Intent(Intent.ACTION_VIEW)
            .addCategory(Intent.CATEGORY_DEFAULT)
            .setDataAndType(Uri.parse("content://$packageName.sample/sample.$ext"), mime)
    }

    /** Whether this app, another one, or none always opens such files, and which other one. */
    private fun opener(ext: String): Pair<String, String?> {
        val i = sample(ext)
        val now = packageManager.resolveActivity(i, PackageManager.MATCH_DEFAULT_ONLY)?.activityInfo?.packageName
        // With no choice made, the answer is the system's own list of apps, which cannot open files itself.
        val able = packageManager.queryIntentActivities(i, PackageManager.MATCH_DEFAULT_ONLY).map { it.activityInfo.packageName }
        return when (now) {
            packageName -> "us" to null
            in able -> "other" to now
            else -> "none" to null
        }
    }

    /** Android lets only the person choose: in its list of apps, or by clearing the choice made for another app. */
    private fun choose(ext: String) {
        val (who, other) = opener(ext)
        startActivity(if (who == "other") Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$other")) else sample(ext))
    }

    /** Copies what another app handed over, since its permission ends soon. */
    private fun receive(i: Intent): List<String> {
        @Suppress("DEPRECATION")
        val uris: List<Uri> = when (i.action) {
            Intent.ACTION_VIEW -> listOfNotNull(i.data)
            Intent.ACTION_SEND -> listOfNotNull(i.getParcelableExtra(Intent.EXTRA_STREAM))
            Intent.ACTION_SEND_MULTIPLE -> i.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM) ?: emptyList()
            else -> emptyList()
        }
        return copy(uris)
    }

    /** Lets the person choose files. Unlike the usual plugin, this keeps their names and never holds a whole file in memory. */
    private fun pick(many: Boolean, pictures: Boolean, result: MethodChannel.Result) {
        val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
            .addCategory(Intent.CATEGORY_OPENABLE)
            .setType(if (pictures) "image/*" else "*/*")
            .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, many)
        choose(i, PICK, result)
    }

    private fun choose(i: Intent, code: Int, result: MethodChannel.Result) {
        if (picking != null) return result.success(emptyList<String>())
        picking = result
        try {
            startActivityForResult(i, code)
        } catch (e: ActivityNotFoundException) {
            picking = null
            result.error("io", e.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK && requestCode != TREE) return
        val result = picking ?: return
        picking = null
        val many = data?.clipData
        val uris = when {
            resultCode != RESULT_OK -> emptyList()
            many != null -> List(many.itemCount) { many.getItemAt(it).uri }
            else -> listOfNotNull(data?.data)
        }
        work.execute {
            val r = runCatching { if (requestCode == PICK) copy(uris) else uris.flatMap { listOf(it.toString(), nameOf(it)) } }
            ui.post { r.fold(result::success) { result.error("io", it.message, null) } }
        }
    }

    private fun copy(uris: List<Uri>): List<String> {
        // Only other apps' content: a file path could point at this app's own keys.
        return uris.filter { it.scheme == "content" && it.authority?.startsWith(packageName) != true }.mapIndexed { n, uri ->
            val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
            val safe = (name ?: uri.lastPathSegment ?: "file").substringAfterLast('/').ifEmpty { "file" }.let { if (it.startsWith("..")) "file" else it }
            val to = File(File(cacheDir, "opened/${System.nanoTime()}-$n").apply { mkdirs() }, safe)
            (contentResolver.openInputStream(uri) ?: throw IOException("empty")).use { from -> to.outputStream().use { from.copyTo(it) } }
            to.path
        }
    }

    private fun mayBrowse() =
        if (Build.VERSION.SDK_INT >= 30) Environment.isExternalStorageManager()
        else checkSelfPermission(Manifest.permission.READ_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED

    /** Whether files can be put into any folder by its path. */
    private fun mayWrite() =
        mayBrowse() && (Build.VERSION.SDK_INT >= 30 || checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) == PackageManager.PERMISSION_GRANTED)

    /** Android 11 and later have a page of their own for this; before, a question is enough. */
    private fun askToBrowse() {
        if (Build.VERSION.SDK_INT < 30) {
            askedBefore = shouldShowRequestPermissionRationale(Manifest.permission.READ_EXTERNAL_STORAGE)
            return requestPermissions(arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE, Manifest.permission.WRITE_EXTERNAL_STORAGE), BROWSE)
        }
        try {
            startActivity(Intent(Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION, Uri.parse("package:$packageName")))
        } catch (e: ActivityNotFoundException) {
            // Some phones only have the list of all apps.
            startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
        }
    }

    /** The usual folders that exist, then the phone's storage and any cards. */
    private fun places(): List<Map<String, String>> {
        @Suppress("DEPRECATION")
        val storage = Environment.getExternalStorageDirectory()
        val usual = listOf(
            "downloads" to Environment.DIRECTORY_DOWNLOADS,
            "documents" to Environment.DIRECTORY_DOCUMENTS,
            "pictures" to Environment.DIRECTORY_PICTURES,
            "camera" to Environment.DIRECTORY_DCIM,
        ).map { (kind, name) -> kind to File(storage, name) }.filter { it.second.isDirectory }
        // This app's own folder on each card tells where the card is.
        val cards = getExternalFilesDirs(null).drop(1).filterNotNull().map { "card" to File(it.path.substringBefore("/Android/")) }
        return (usual + ("storage" to storage) + cards).map { (kind, f) -> mapOf("kind" to kind, "path" to f.path) }
    }

    private fun withPermission(f: () -> Unit) {
        val p = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (Build.VERSION.SDK_INT >= 29 || checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED) return f()
        waiting = f
        requestPermissions(arrayOf(p), 1)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == BROWSE) {
            // After two refusals Android no longer asks, so only its settings help.
            val silent = !askedBefore && !shouldShowRequestPermissionRationale(Manifest.permission.READ_EXTERNAL_STORAGE)
            if (!mayBrowse() && silent) startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")))
            return
        }
        // Without permission the copy fails, and the app says so.
        waiting?.invoke()
        waiting = null
    }

    private fun rootOf(tree: Uri) = DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))

    private fun nameOf(tree: Uri): String = runCatching {
        contentResolver.query(rootOf(tree), arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        }
    }.getOrNull() ?: tree.lastPathSegment ?: tree.toString()

    /** Copies a file or folder into one that the person chose through the system, which finds a free name. Leaves nothing half done. */
    private fun publishTo(from: File, tree: Uri): String {
        var first: Uri? = null
        fun put(f: File, into: Uri) {
            val type = if (f.isDirectory) DocumentsContract.Document.MIME_TYPE_DIR else mimeOf(f)
            val to = DocumentsContract.createDocument(contentResolver, into, type, f.name) ?: throw IOException(f.name)
            if (first == null) first = to
            if (f.isDirectory) return (f.listFiles() ?: throw IOException(f.name)).forEach { put(it, to) }
            (contentResolver.openOutputStream(to) ?: throw IOException(f.name)).use { out -> f.inputStream().use { it.copyTo(out) } }
        }
        try {
            put(from, rootOf(tree))
        } catch (e: Exception) {
            first?.let { runCatching { DocumentsContract.deleteDocument(contentResolver, it) } }
            throw e
        }
        return from.name
    }

    /** Newer versions of Android notice new files by themselves. */
    private fun announce(made: File) {
        if (Build.VERSION.SDK_INT >= 30) return
        val files = made.walkTopDown().filter { it.isFile }.map { it.path }.toList()
        MediaScannerConnection.scanFile(this, files.toTypedArray(), null, null)
    }

    private fun mimeOf(f: File) = MimeTypeMap.getSingleton().getMimeTypeFromExtension(f.extension.lowercase()) ?: "application/octet-stream"

    /** Opens a folder in IngUn Explorer, in a new tab where it is open already. */
    private fun showInExplorer(folder: String) = startActivity(
        Intent().setClassName(EXPLORER, "$EXPLORER.MainActivity")
            .putExtra("ingun.path", folder)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
    )

    /** Copies a file or folder to Download/IngUn Compress and returns the path it got there. */
    private fun publish(from: File): String {
        val base = "${Environment.DIRECTORY_DOWNLOADS}/IngUn Compress"
        @Suppress("DEPRECATION")
        val there = File(Environment.getExternalStorageDirectory(), base)
        if (!from.isDirectory) return File(there, save(from, base)).path
        val name = if (Build.VERSION.SDK_INT >= 29) from.name + stamp(base, from.name) else from.name
        from.walkTopDown().filter { it.isFile }.forEach {
            val sub = it.parentFile!!.relativeTo(from).path
            save(it, listOf(base, name, sub).filter(String::isNotEmpty).joinToString("/"))
        }
        return File(there, name).path
    }

    /** A suffix when this folder name is taken, so two archives never mix. */
    private fun stamp(base: String, name: String): String {
        val col = MediaStore.MediaColumns.RELATIVE_PATH
        fun taken(n: String) = contentResolver.query(
            MediaStore.Downloads.EXTERNAL_CONTENT_URI, arrayOf(col), "$col = ? OR substr($col, 1, ?) = ?",
            arrayOf("$base/$n/", "${"$base/$n/".length}", "$base/$n/"), null,
        )?.use { it.count > 0 } ?: false
        if (!taken(name)) return ""
        return generateSequence(2) { it + 1 }.map { " ($it)" }.first { !taken(name + it) }
    }

    private fun save(f: File, dir: String): String {
        if (Build.VERSION.SDK_INT < 29) {
            val folder = File(Environment.getExternalStorageDirectory(), dir).apply { mkdirs() }
            val to = generateSequence(1) { it + 1 }
                .map { File(folder, if (it == 1) f.name else "${f.nameWithoutExtension} ($it)${if (f.extension.isEmpty()) "" else "." + f.extension}") }
                .first { !it.exists() }
            f.copyTo(to)
            MediaScannerConnection.scanFile(this, arrayOf(to.path), null, null)
            return to.name
        }
        val v = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, f.name)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeOf(f))
            put(MediaStore.MediaColumns.RELATIVE_PATH, dir)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v) ?: throw IOException("Downloads")
        try {
            (contentResolver.openOutputStream(uri) ?: throw IOException("Downloads")).use { to -> f.inputStream().use { it.copyTo(to) } }
            contentResolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
        return contentResolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use {
            if (it.moveToFirst()) it.getString(0) else null
        } ?: f.name
    }

    private companion object {
        const val PICK = 2
        const val BROWSE = 3
        const val TREE = 4
        const val EXPLORER = "com.ingun.explorer"
    }
}
