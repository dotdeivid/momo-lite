package dev.momo.momo

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Hosts the Flutter UI and routes the `dev.momo/platform` channel. It owns what needs the
 * activity (pickers and their results, intents, window flags, share sheet) and hands the
 * storage work to [DocumentStore] and [LinkResolver].
 */
class MainActivity : FlutterActivity() {
    private lateinit var channel: MethodChannel

    // Opening a document never waits behind image reads.
    private val io = Executors.newSingleThreadExecutor()
    private val heavy = Executors.newFixedThreadPool(HEAVY_THREADS)
    private val main = Handler(Looper.getMainLooper())

    private var pendingResult: MethodChannel.Result? = null
    private var pendingKind = KIND_DOCUMENT
    private var initialUri: Uri? = null
    private var initialSharedIntent: Intent? = null
    private val documents by lazy { DocumentStore(applicationContext) }
    private val links by lazy { LinkResolver(applicationContext) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The process died while a picker was open: the Dart side that asked is gone, but
        // the result still arrives (see onActivityResult).
        savedInstanceState?.getString(STATE_KIND)?.let { pendingKind = it }
        if (savedInstanceState == null) {
            initialUri = viewUri(intent)
            if (intent?.action == Intent.ACTION_SEND) initialSharedIntent = intent
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        if (pendingResult != null) outState.putString(STATE_KIND, pendingKind)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(::onMethodCall)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action == Intent.ACTION_SEND) {
            io.execute {
                val shared = try {
                    documents.readShared(intent)
                } catch (_: Exception) {
                    null
                }
                if (shared != null) main.post { channel.invokeMethod("onSharedText", shared) }
            }
            return
        }
        val uri = viewUri(intent) ?: return
        channel.invokeMethod("onOpenUri", uri.toString())
    }

    private fun viewUri(intent: Intent?): Uri? {
        if (intent == null || intent.action != Intent.ACTION_VIEW) return null
        return intent.data
    }

    private fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getInitialUri" -> {
                result.success(initialUri?.toString())
                initialUri = null
            }
            "getInitialSharedText" -> {
                val shared = initialSharedIntent
                initialSharedIntent = null
                if (shared == null) result.success(null) else background(result) { documents.readShared(shared) }
            }
            "openDocument" -> launchPicker(result, KIND_DOCUMENT) {
                Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf("text/markdown", "text/x-markdown", "text/plain", "application/octet-stream"),
                    )
                }
            }
            "readDocument" -> background(result) {
                documents.readDocument(Uri.parse(call.argument<String>("uri")!!))
            }
            "resolveRelative" -> background(result) {
                links.resolveRelative(call.argument<String>("baseUri"), call.argument<String>("relativePath") ?: "")
            }
            "readImage" -> background(result, heavy) {
                documents.readImage(Uri.parse(call.argument<String>("uri")!!))
            }
            "pickFolder" -> {
                val initial = call.argument<String>("initialUri")?.let(Uri::parse)
                    ?: DocumentsContract.buildDocumentUri(LinkResolver.EXTERNAL_STORAGE, "primary:Documents")
                launchPicker(result, KIND_FOLDER) {
                    Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
                        addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
                        )
                        putExtra(DocumentsContract.EXTRA_INITIAL_URI, initial)
                    }
                }
            }
            "parentFolderHint" -> background(result) {
                links.parentFolderHint(Uri.parse(call.argument<String>("uri")!!))
            }
            "setKeepScreenOn" -> {
                val on = call.argument<Boolean>("on") ?: false
                runOnUiThread {
                    if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                    else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            }
            "share" -> {
                try {
                    share(call.argument<String>("uri"), call.argument<String>("text") ?: "", call.argument<String>("name") ?: "")
                    result.success(null)
                } catch (e: Exception) {
                    result.error("share", e.message ?: e.javaClass.simpleName, null)
                }
            }
            "openUrl" -> {
                try {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url")!!)))
                    result.success(true)
                } catch (e: ActivityNotFoundException) {
                    result.success(false)
                }
            }
            "appVersion" -> {
                val info = packageManager.getPackageInfo(packageName, 0)
                val build = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    info.longVersionCode
                } else {
                    @Suppress("DEPRECATION") info.versionCode.toLong()
                }
                result.success(mapOf("name" to (info.versionName ?: ""), "build" to build.toString()))
            }
            else -> result.notImplemented()
        }
    }

    private fun launchPicker(result: MethodChannel.Result, kind: String, build: () -> Intent) {
        if (pendingResult != null) {
            result.error("busy", "Another picker is already open", null)
            return
        }
        pendingResult = result
        pendingKind = kind
        try {
            startActivityForResult(build(), REQUEST_PICK)
        } catch (e: ActivityNotFoundException) {
            pendingResult = null
            result.error("no_picker", "No document picker available", null)
        }
    }

    @Deprecated("Uses the platform activity result API available on FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK) return
        val result = pendingResult
        val kind = pendingKind
        pendingResult = null
        pendingKind = KIND_DOCUMENT
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result?.success(null)
            return
        }
        documents.persist(uri)
        // No Dart call is waiting (the process was recreated): the grant above is enough.
        if (result == null) return
        background(result) {
            if (kind == KIND_FOLDER) {
                val root = DocumentsContract.buildDocumentUriUsingTree(uri, DocumentsContract.getTreeDocumentId(uri))
                mapOf("uri" to uri.toString(), "name" to documents.displayName(root))
            } else {
                documents.readDocument(uri)
            }
        }
    }

    private fun background(
        result: MethodChannel.Result,
        executor: java.util.concurrent.Executor = io,
        work: () -> Any?,
    ) {
        executor.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Throwable) {
                // Errors too (e.g. OutOfMemoryError), so Dart always gets an answer.
                main.post { result.error("io", e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    private fun share(uri: String?, text: String, name: String) {
        val send = Intent(Intent.ACTION_SEND)
        if (uri != null) {
            val stream = Uri.parse(uri)
            // Providers often report .md as application/octet-stream: keep only a specific type.
            val reported = contentResolver.getType(stream)?.takeIf { it != "application/octet-stream" }
            send.type = reported ?: documents.mimeFromName(name) ?: "text/markdown"
            send.putExtra(Intent.EXTRA_STREAM, stream)
            send.clipData = android.content.ClipData.newRawUri(name, stream)
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } else {
            send.type = "text/plain"
            send.putExtra(Intent.EXTRA_TEXT, text)
            send.putExtra(Intent.EXTRA_SUBJECT, name)
        }
        startActivity(Intent.createChooser(send, null))
    }

    companion object {
        private const val CHANNEL = "dev.momo/platform"
        private const val REQUEST_PICK = 4107
        private const val HEAVY_THREADS = 3
        private const val STATE_KIND = "pendingKind"
        private const val KIND_DOCUMENT = "document"
        private const val KIND_FOLDER = "folder"
    }
}
