package com.edentech.mm2

import android.Manifest
import android.annotation.SuppressLint
import android.app.DownloadManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.Message
import android.provider.MediaStore
import android.util.Base64
import android.view.View
import android.view.ViewGroup
import android.webkit.CookieManager
import android.webkit.GeolocationPermissions
import android.webkit.JavascriptInterface
import android.webkit.PermissionRequest
import android.webkit.RenderProcessGoneDetail
import android.webkit.URLUtil
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.edentech.mm2.databinding.ActivityMainBinding
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream

/**
 * Full-featured WebView shell for the website configured in ProjectSetting (START_URL / APP_HOST).
 *
 * Supported: JavaScript, cookies (incl. third-party), localStorage/IndexedDB, file upload,
 * downloads (normal, blob: and data: links), popups / target=_blank, camera, microphone,
 * geolocation, fullscreen video, zoom, pull-to-refresh, back navigation, deep links,
 * tel:/mailto:/whatsapp:/intent: links, offline error page and state restore.
 *
 * Not possible inside any Android WebView: web push notifications, service-worker install
 * prompts and Google sign-in (Google blocks OAuth inside embedded WebViews).
 */
class MainActivity : AppCompatActivity() {

    private lateinit var binding: ActivityMainBinding
    private val webView: WebView get() = binding.webView

    private val mainHandler = Handler(Looper.getMainLooper())

    // File chooser (<input type="file">)
    private var filePathCallback: ValueCallback<Array<Uri>>? = null
    private val fileChooserLauncher =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
            val uris = WebChromeClient.FileChooserParams.parseResult(result.resultCode, result.data)
            filePathCallback?.onReceiveValue(uris)
            filePathCallback = null
        }

    // Runtime permissions requested on behalf of the web page
    private var pendingPermissionAction: ((Map<String, Boolean>) -> Unit)? = null
    private val permissionLauncher =
        registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
            val action = pendingPermissionAction
            pendingPermissionAction = null
            action?.invoke(result)
        }

    // Fullscreen video
    private var customView: View? = null
    private var customViewCallback: WebChromeClient.CustomViewCallback? = null

    // Only the app's own site may use the JavaScript bridge
    @Volatile
    private var currentPageIsInternal = false

    private var lastFailedUrl: String? = null

    // ---------------------------------------------------------------------------------------------
    // Lifecycle
    // ---------------------------------------------------------------------------------------------

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        binding = ActivityMainBinding.inflate(layoutInflater)
        setContentView(binding.root)

        setupInsets()
        setupWebView()
        setupSwipeRefresh()

        binding.retryButton.setOnClickListener {
            binding.errorView.visibility = View.GONE
            val target = lastFailedUrl ?: webView.url ?: BuildConfig.START_URL
            webView.loadUrl(target)
        }

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                when {
                    customView != null -> hideCustomView()
                    binding.errorView.visibility == View.VISIBLE && !webView.canGoBack() -> finish()
                    webView.canGoBack() -> {
                        binding.errorView.visibility = View.GONE
                        webView.goBack()
                    }
                    else -> {
                        isEnabled = false
                        onBackPressedDispatcher.onBackPressed()
                    }
                }
            }
        })

        if (savedInstanceState != null) {
            webView.restoreState(savedInstanceState)
        } else {
            webView.loadUrl(deepLinkUrl(intent) ?: BuildConfig.START_URL)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        deepLinkUrl(intent)?.let { webView.loadUrl(it) }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        webView.saveState(outState)
    }

    override fun onResume() {
        super.onResume()
        webView.onResume()
    }

    override fun onPause() {
        CookieManager.getInstance().flush()
        webView.onPause()
        super.onPause()
    }

    override fun onDestroy() {
        filePathCallback?.onReceiveValue(null)
        filePathCallback = null
        (webView.parent as? ViewGroup)?.removeView(webView)
        webView.removeJavascriptInterface(BRIDGE_NAME)
        webView.destroy()
        super.onDestroy()
    }

    // ---------------------------------------------------------------------------------------------
    // Setup
    // ---------------------------------------------------------------------------------------------

    private fun setupInsets() {
        WindowCompat.getInsetsController(window, binding.root).isAppearanceLightStatusBars = false
        ViewCompat.setOnApplyWindowInsetsListener(binding.root) { view, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.ime()
            )
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
    }

    private fun setupSwipeRefresh() {
        binding.swipeRefresh.setColorSchemeResources(R.color.brand_green, R.color.brand_yellow)
        binding.swipeRefresh.setOnRefreshListener { webView.reload() }
        // Only allow pull-to-refresh when the page is scrolled to the very top
        binding.swipeRefresh.setOnChildScrollUpCallback { _, _ -> webView.scrollY > 0 }
    }

    @SuppressLint("SetJavaScriptEnabled", "JavascriptInterface")
    private fun setupWebView() {
        WebView.setWebContentsDebuggingEnabled(BuildConfig.DEBUG)

        val cookies = CookieManager.getInstance()
        cookies.setAcceptCookie(true)
        cookies.setAcceptThirdPartyCookies(webView, true)

        with(webView.settings) {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = true
            mediaPlaybackRequiresUserGesture = false
            useWideViewPort = true
            loadWithOverviewMode = true
            setSupportZoom(true)
            builtInZoomControls = true
            displayZoomControls = false
            mixedContentMode = WebSettings.MIXED_CONTENT_COMPATIBILITY_MODE
            javaScriptCanOpenWindowsAutomatically = true
            setSupportMultipleWindows(true)
            setGeolocationEnabled(true)
            cacheMode = WebSettings.LOAD_DEFAULT
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) safeBrowsingEnabled = true
        }

        webView.addJavascriptInterface(BlobBridge(), BRIDGE_NAME)
        webView.setDownloadListener { url, userAgent, contentDisposition, mimeType, _ ->
            handleDownload(url, userAgent, contentDisposition, mimeType)
        }
        webView.webViewClient = AppWebViewClient()
        webView.webChromeClient = AppWebChromeClient()
    }

    // ---------------------------------------------------------------------------------------------
    // URL routing
    // ---------------------------------------------------------------------------------------------

    private fun deepLinkUrl(intent: Intent?): String? {
        val data = intent?.data ?: return null
        return if (intent.action == Intent.ACTION_VIEW && isInternal(data)) data.toString() else null
    }

    private fun isInternal(uri: Uri): Boolean {
        val host = uri.host?.lowercase() ?: return false
        val app = BuildConfig.APP_HOST.lowercase()
        return host == app || host.endsWith(".$app")
    }

    /** Returns true if the URL was handled outside the WebView. */
    private fun routeExternally(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase() ?: return false
        return when (scheme) {
            "http", "https" -> if (isInternal(uri)) false else openExternal(Intent(Intent.ACTION_VIEW, uri))
            "about", "javascript", "blob", "data" -> false
            "file", "content" -> true // never load local files
            "intent" -> openIntentUri(uri.toString())
            else -> openExternal(Intent(Intent.ACTION_VIEW, uri)) // tel:, mailto:, sms:, geo:, whatsapp:, market: ...
        }
    }

    private fun openExternal(intent: Intent): Boolean {
        intent.addCategory(Intent.CATEGORY_BROWSABLE)
        intent.flags = intent.flags or Intent.FLAG_ACTIVITY_NEW_TASK
        return try {
            startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            Toast.makeText(this, R.string.no_app_found, Toast.LENGTH_SHORT).show()
            true
        }
    }

    private fun openIntentUri(url: String): Boolean {
        return try {
            val intent = Intent.parseUri(url, Intent.URI_INTENT_SCHEME)
            // Sanitise: a web page must not target a specific component or selector
            intent.component = null
            intent.selector = null
            try {
                intent.addCategory(Intent.CATEGORY_BROWSABLE)
                intent.flags = intent.flags or Intent.FLAG_ACTIVITY_NEW_TASK
                startActivity(intent)
            } catch (e: ActivityNotFoundException) {
                val fallback = intent.getStringExtra("browser_fallback_url")
                if (fallback != null && fallback.startsWith("http")) {
                    webView.loadUrl(fallback)
                } else {
                    Toast.makeText(this, R.string.no_app_found, Toast.LENGTH_SHORT).show()
                }
            }
            true
        } catch (e: Exception) {
            true
        }
    }

    // ---------------------------------------------------------------------------------------------
    // Downloads
    // ---------------------------------------------------------------------------------------------

    private fun handleDownload(url: String, userAgent: String?, contentDisposition: String?, mimeType: String?) {
        when {
            url.startsWith("blob:") -> downloadBlob(url, mimeType, contentDisposition)
            url.startsWith("data:") -> downloadDataUrl(url, contentDisposition)
            else -> ensureStoragePermission { downloadWithManager(url, userAgent, contentDisposition, mimeType) }
        }
    }

    /** Android 9 and older need WRITE_EXTERNAL_STORAGE to save into Downloads. */
    private fun ensureStoragePermission(action: () -> Unit) {
        if (Build.VERSION.SDK_INT > Build.VERSION_CODES.P ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            action()
            return
        }
        pendingPermissionAction = { result ->
            if (result[Manifest.permission.WRITE_EXTERNAL_STORAGE] == true) action()
            else Toast.makeText(this, R.string.download_failed, Toast.LENGTH_SHORT).show()
        }
        permissionLauncher.launch(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE))
    }

    private fun downloadWithManager(url: String, userAgent: String?, contentDisposition: String?, mimeType: String?) {
        try {
            val fileName = URLUtil.guessFileName(url, contentDisposition, mimeType)
            val request = DownloadManager.Request(Uri.parse(url)).apply {
                setTitle(fileName)
                if (!mimeType.isNullOrBlank()) setMimeType(mimeType)
                CookieManager.getInstance().getCookie(url)?.let { addRequestHeader("Cookie", it) }
                if (!userAgent.isNullOrBlank()) addRequestHeader("User-Agent", userAgent)
                webView.url?.let { addRequestHeader("Referer", it) }
                setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName)
            }
            (getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager).enqueue(request)
            Toast.makeText(this, getString(R.string.download_started, fileName), Toast.LENGTH_SHORT).show()
        } catch (e: Exception) {
            Toast.makeText(this, R.string.download_failed, Toast.LENGTH_SHORT).show()
        }
    }

    private fun downloadDataUrl(url: String, contentDisposition: String?) {
        try {
            val comma = url.indexOf(',')
            val header = url.substring(5, comma) // after "data:"
            val mime = header.substringBefore(';').ifBlank { "application/octet-stream" }
            val payload = url.substring(comma + 1)
            val bytes = if (header.contains(";base64")) Base64.decode(payload, Base64.DEFAULT)
            else Uri.decode(payload).toByteArray()
            val name = URLUtil.guessFileName(url, contentDisposition, mime)
            ensureStoragePermission { saveBytes(bytes, mime, name) }
        } catch (e: Exception) {
            Toast.makeText(this, R.string.download_failed, Toast.LENGTH_SHORT).show()
        }
    }

    /** blob: URLs only exist inside the page, so we read them with JavaScript and hand the bytes over. */
    private fun downloadBlob(blobUrl: String, mimeType: String?, contentDisposition: String?) {
        val name = URLUtil.guessFileName(blobUrl, contentDisposition, mimeType)
        val script = """
            (function() {
              var xhr = new XMLHttpRequest();
              xhr.open('GET', ${JSONObject.quote(blobUrl)}, true);
              xhr.responseType = 'blob';
              xhr.onload = function() {
                var reader = new FileReader();
                reader.onloadend = function() {
                  var s = String(reader.result || '');
                  $BRIDGE_NAME.saveBase64(s.substring(s.indexOf(',') + 1),
                    ${JSONObject.quote(mimeType ?: "application/octet-stream")}, ${JSONObject.quote(name)});
                };
                reader.readAsDataURL(xhr.response);
              };
              xhr.onerror = function() { $BRIDGE_NAME.failed(); };
              xhr.send();
            })();
        """.trimIndent()
        webView.evaluateJavascript(script, null)
    }

    /** Called from any thread. Saves into the public Downloads folder. */
    private fun saveBytes(bytes: ByteArray, mime: String, fileName: String) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                    put(MediaStore.Downloads.MIME_TYPE, mime)
                    put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("insert failed")
                contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
            } else {
                @Suppress("DEPRECATION")
                val dir = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
                dir.mkdirs()
                FileOutputStream(File(dir, fileName)).use { it.write(bytes) }
            }
            runOnUiThread {
                Toast.makeText(this, getString(R.string.download_saved, fileName), Toast.LENGTH_LONG).show()
            }
        } catch (e: Exception) {
            runOnUiThread { Toast.makeText(this, R.string.download_failed, Toast.LENGTH_SHORT).show() }
        }
    }

    /** JavaScript bridge used only for blob: downloads. */
    private inner class BlobBridge {
        @JavascriptInterface
        fun saveBase64(base64: String, mime: String, name: String) {
            if (!currentPageIsInternal) return
            try {
                val bytes = Base64.decode(base64, Base64.DEFAULT)
                val safeName = name.replace(Regex("[\\\\/:*?\"<>|]"), "_")
                if (Build.VERSION.SDK_INT > Build.VERSION_CODES.P ||
                    ContextCompat.checkSelfPermission(
                        this@MainActivity, Manifest.permission.WRITE_EXTERNAL_STORAGE
                    ) == PackageManager.PERMISSION_GRANTED
                ) {
                    saveBytes(bytes, mime, safeName)
                } else {
                    runOnUiThread { Toast.makeText(this@MainActivity, R.string.download_failed, Toast.LENGTH_SHORT).show() }
                }
            } catch (e: Exception) {
                runOnUiThread { Toast.makeText(this@MainActivity, R.string.download_failed, Toast.LENGTH_SHORT).show() }
            }
        }

        @JavascriptInterface
        fun failed() {
            runOnUiThread { Toast.makeText(this@MainActivity, R.string.download_failed, Toast.LENGTH_SHORT).show() }
        }
    }

    // ---------------------------------------------------------------------------------------------
    // Fullscreen video
    // ---------------------------------------------------------------------------------------------

    private fun showCustomView(view: View, callback: WebChromeClient.CustomViewCallback) {
        if (customView != null) {
            callback.onCustomViewHidden()
            return
        }
        customView = view
        customViewCallback = callback
        binding.fullscreenContainer.addView(
            view,
            ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
        )
        binding.fullscreenContainer.visibility = View.VISIBLE
        binding.swipeRefresh.visibility = View.GONE
        setSystemBarsHidden(true)
    }

    private fun hideCustomView() {
        val view = customView ?: return
        binding.fullscreenContainer.removeView(view)
        binding.fullscreenContainer.visibility = View.GONE
        binding.swipeRefresh.visibility = View.VISIBLE
        customViewCallback?.onCustomViewHidden()
        customView = null
        customViewCallback = null
        setSystemBarsHidden(false)
    }

    private fun setSystemBarsHidden(hidden: Boolean) {
        val controller = WindowInsetsControllerCompat(window, binding.root)
        if (hidden) {
            controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            controller.hide(WindowInsetsCompat.Type.systemBars())
        } else {
            controller.show(WindowInsetsCompat.Type.systemBars())
        }
    }

    // ---------------------------------------------------------------------------------------------
    // Permissions requested by web pages (camera, microphone, location)
    // ---------------------------------------------------------------------------------------------

    private fun hasPermission(permission: String) =
        ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED

    // ---------------------------------------------------------------------------------------------
    // WebViewClient
    // ---------------------------------------------------------------------------------------------

    private inner class AppWebViewClient : WebViewClient() {

        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean =
            routeExternally(request.url)

        override fun onPageStarted(view: WebView, url: String, favicon: Bitmap?) {
            currentPageIsInternal = isInternal(Uri.parse(url))
            binding.progressBar.visibility = View.VISIBLE
            if (binding.errorView.visibility == View.VISIBLE && url == lastFailedUrl) {
                // retry in progress; keep error hidden
                binding.errorView.visibility = View.GONE
            }
        }

        override fun onPageFinished(view: WebView, url: String) {
            binding.progressBar.visibility = View.GONE
            binding.swipeRefresh.isRefreshing = false
            CookieManager.getInstance().flush()
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (request.isForMainFrame) {
                lastFailedUrl = request.url.toString()
                binding.swipeRefresh.isRefreshing = false
                binding.progressBar.visibility = View.GONE
                binding.errorView.visibility = View.VISIBLE
            }
        }

        // If the WebView's renderer crashes (e.g. low memory), recreate it instead of killing the app
        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            val parent = view.parent as? ViewGroup
            parent?.removeView(view)
            view.destroy()
            recreate()
            return true
        }
    }

    // ---------------------------------------------------------------------------------------------
    // WebChromeClient
    // ---------------------------------------------------------------------------------------------

    private inner class AppWebChromeClient : WebChromeClient() {

        override fun onProgressChanged(view: WebView, newProgress: Int) {
            binding.progressBar.progress = newProgress
            binding.progressBar.visibility = if (newProgress in 1..99) View.VISIBLE else View.GONE
        }

        // <input type="file">
        override fun onShowFileChooser(
            webView: WebView,
            callback: ValueCallback<Array<Uri>>,
            params: WebChromeClient.FileChooserParams
        ): Boolean {
            filePathCallback?.onReceiveValue(null)
            filePathCallback = callback
            return try {
                fileChooserLauncher.launch(params.createIntent())
                true
            } catch (e: ActivityNotFoundException) {
                filePathCallback = null
                callback.onReceiveValue(null)
                false
            }
        }

        // Camera / microphone requested by the page (getUserMedia)
        override fun onPermissionRequest(request: PermissionRequest) {
            runOnUiThread {
                if (!isInternal(request.origin)) {
                    request.deny()
                    return@runOnUiThread
                }
                val needed = mutableListOf<String>()
                val allowed = mutableListOf<String>()
                for (resource in request.resources) {
                    when (resource) {
                        PermissionRequest.RESOURCE_VIDEO_CAPTURE -> {
                            needed.add(Manifest.permission.CAMERA); allowed.add(resource)
                        }
                        PermissionRequest.RESOURCE_AUDIO_CAPTURE -> {
                            needed.add(Manifest.permission.RECORD_AUDIO); allowed.add(resource)
                        }
                        PermissionRequest.RESOURCE_PROTECTED_MEDIA_ID -> allowed.add(resource)
                    }
                }
                if (allowed.isEmpty()) {
                    request.deny()
                    return@runOnUiThread
                }
                val missing = needed.filter { !hasPermission(it) }
                if (missing.isEmpty()) {
                    request.grant(allowed.toTypedArray())
                } else {
                    pendingPermissionAction = { result ->
                        val granted = allowed.filter { res ->
                            when (res) {
                                PermissionRequest.RESOURCE_VIDEO_CAPTURE -> result[Manifest.permission.CAMERA] == true || hasPermission(Manifest.permission.CAMERA)
                                PermissionRequest.RESOURCE_AUDIO_CAPTURE -> result[Manifest.permission.RECORD_AUDIO] == true || hasPermission(Manifest.permission.RECORD_AUDIO)
                                else -> true
                            }
                        }
                        if (granted.isEmpty()) request.deny() else request.grant(granted.toTypedArray())
                    }
                    permissionLauncher.launch(missing.toTypedArray())
                }
            }
        }

        // Location requested by the page (navigator.geolocation)
        override fun onGeolocationPermissionsShowPrompt(
            origin: String,
            callback: GeolocationPermissions.Callback
        ) {
            if (!isInternal(Uri.parse(origin))) {
                callback.invoke(origin, false, false)
                return
            }
            val fine = Manifest.permission.ACCESS_FINE_LOCATION
            val coarse = Manifest.permission.ACCESS_COARSE_LOCATION
            if (hasPermission(fine) || hasPermission(coarse)) {
                callback.invoke(origin, true, false)
            } else {
                pendingPermissionAction = { result ->
                    val ok = result[fine] == true || result[coarse] == true
                    callback.invoke(origin, ok, false)
                }
                permissionLauncher.launch(arrayOf(fine, coarse))
            }
        }

        // window.open() / target="_blank"
        override fun onCreateWindow(
            view: WebView,
            isDialog: Boolean,
            isUserGesture: Boolean,
            resultMsg: Message
        ): Boolean {
            val popup = WebView(view.context)
            popup.webViewClient = object : WebViewClient() {
                private var handled = false

                private fun route(uri: Uri) {
                    if (handled) return
                    handled = true
                    if (!routeExternally(uri)) {
                        if (uri.scheme == "http" || uri.scheme == "https") this@MainActivity.webView.loadUrl(uri.toString())
                    }
                    mainHandler.post { popup.destroy() }
                }

                override fun shouldOverrideUrlLoading(v: WebView, request: WebResourceRequest): Boolean {
                    route(request.url)
                    return true
                }

                override fun onPageStarted(v: WebView, url: String, favicon: Bitmap?) {
                    if (url != "about:blank") {
                        v.stopLoading()
                        route(Uri.parse(url))
                    }
                }
            }
            val transport = resultMsg.obj as WebView.WebViewTransport
            transport.webView = popup
            resultMsg.sendToTarget()
            return true
        }

        // Fullscreen <video>
        override fun onShowCustomView(view: View, callback: WebChromeClient.CustomViewCallback) = showCustomView(view, callback)

        override fun onHideCustomView() = hideCustomView()
    }

    private companion object {
        const val BRIDGE_NAME = "AndroidBridge"
    }
}
