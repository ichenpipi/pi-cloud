package com.ichenpipi.picloud

import android.Manifest
import android.app.Activity
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.Network
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.util.Base64
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsAnimation
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.Inet4Address
import java.net.Inet6Address
import java.security.SecureRandom
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

/**
 * Pi Cloud 主 Activity
 *
 * 继承 [FlutterFragmentActivity] 以满足 Android BiometricPrompt（local_auth）前置要求，
 * 并注册隐私窗口通道（`FLAG_SECURE`）与系统 SAF 文档选择通道（支持 JSON 备份、私钥文本与 SFTP 大文件上传）。
 */
class MainActivity : FlutterFragmentActivity() {
    /**
     * 隐私防截屏控制通道名称
     */
    private val privacyChannelName = "com.ichenpipi.picloud/privacy"

    /**
     * 原生文档选择通道名称
     */
    private val documentPickerChannelName = "com.ichenpipi.picloud/document_picker"

    /**
     * 后台保活控制通道名称
     */
    private val keepAliveChannelName = "com.ichenpipi.picloud/keepalive"

    /**
     * 统一配置凭据加解密通道名称
     */
    private val profileCryptoChannelName = "com.ichenpipi.picloud/profile_crypto"

    /**
     * 原生网络接口链路详情通道名称（网关与 DNS）
     */
    private val networkInfoChannelName = "com.ichenpipi.picloud/network_info"

    /**
     * 原生输入法动画非对称提交通道名称（供工作台 WebView 避让软键盘）
     */
    private val imeInsetsChannelName = "com.ichenpipi.picloud/ime_insets"

    /**
     * Android 13+ 通知权限申请请求码
     */
    private val notificationPermissionRequestCode = 9051

    /**
     * 后台保活方法通道实例
     */
    private var keepAliveMethodChannel: MethodChannel? = null

    /**
     * 输入法动画非对称提交方法通道实例
     */
    private var imeInsetsMethodChannel: MethodChannel? = null

    /**
     * 是否已为 `decorView` 安装 Android 11+ 输入法动画回调
     */
    private var imeCallbackInstalled = false

    /**
     * 当前是否正处于输入法窗口插槽动画过程中
     */
    private var imeAnimationActive = false

    /**
     * 本轮输入法动画是否已完成高度提交（避免动画剩余帧与弹簧尾帧重复触发）
     */
    private var imeAnimationCommitted = false

    /**
     * 本轮输入法动画是否为弹出或变高方向
     */
    private var imeIsExpanding = false

    /**
     * `onPrepare` 之后由 `onApplyWindowInsets` 捕获的本轮目标输入法高度（物理像素）
     */
    private var pendingTargetImeBottomPx = 0

    /**
     * 当前正在执行弹出动画的目标输入法高度（物理像素）
     */
    private var imeTargetBottomPx = 0

    /**
     * 最近一次已提交给 Flutter 层的输入法底部高度（物理像素，`-1` 表示尚未初始化）
     */
    private var lastCommittedImeBottomPx = -1

    /**
     * 挂起中的通知权限请求回调
     */
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    /**
     * 监听前台通知「全部断开」动作的广播接收器
     */
    private val disconnectAllReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == KeepAliveService.BROADCAST_DISCONNECT_ALL) {
                runOnUiThread {
                    keepAliveMethodChannel?.invokeMethod("disconnectAll", null)
                }
            }
        }
    }

    /**
     * 是否已注册断开广播接收器
     */
    private var receiverRegistered = false

    /**
     * 打开 JSON 文档的请求码
     */
    private val pickJsonRequestCode = 9041

    /**
     * 打开通用 UTF-8 文本文件（如 SSH 私钥）的请求码
     */
    private val pickTextRequestCode = 9042

    /**
     * 打开任意本地文件并流式拷入缓存目录（供 SFTP 上传）的请求码
     */
    private val pickUploadFileRequestCode = 9043

    /**
     * 通过系统 SAF 保存文件的请求码（Android 7-9 回退）
     */
    private val saveDocumentRequestCode = 9044

    /**
     * 应用默认下载与导出相对目录（`Download/PiCloud`）
     */
    private val defaultDownloadRelativePath = "${Environment.DIRECTORY_DOWNLOADS}/PiCloud"

    /**
     * 挂起中的文档选择结果回调
     */
    private var pendingPickerResult: MethodChannel.Result? = null

    /**
     * 挂起中的待写入 UTF-8 文本内容（Android 7-9 SAF 回退用）
     */
    private var pendingSaveTextContent: String? = null

    /**
     * 挂起中的待流式拷贝本地源文件路径（Android 7-9 SAF 回退用）
     */
    private var pendingSaveSourcePath: String? = null

    /**
     * 挂起中的待写入文件 MIME 类型（Android 7-9 SAF 回退用）
     */
    private var pendingSaveMimeType: String = "application/octet-stream"

    /**
     * 用于在后台线程执行 SAF 文档读取与大文件流式拷贝的单线程执行器
     */
    private val ioExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    /**
     * 初始化窗口自动填充属性，确保系统自动填充框架可遍历宿主视图树
     */
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            window.decorView.importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_YES
        }
        val filter = IntentFilter(KeepAliveService.BROADCAST_DISCONNECT_ALL)
        ContextCompat.registerReceiver(
            this,
            disconnectAllReceiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        receiverRegistered = true
        cleanupStaleUploadCacheAsync()
    }

    /**
     * 释放广播接收器、输入法动画监听与后台 I/O 执行器
     */
    override fun onDestroy() {
        if (imeCallbackInstalled && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.decorView.setWindowInsetsAnimationCallback(null)
            window.decorView.setOnApplyWindowInsetsListener(null)
            imeCallbackInstalled = false
        }
        imeInsetsMethodChannel = null
        if (receiverRegistered) {
            unregisterReceiver(disconnectAllReceiver)
            receiverRegistered = false
        }
        ioExecutor.shutdown()
        super.onDestroy()
    }

    /**
     * 异步清理超过 24 小时的历史 SFTP 上传临时缓存文件
     */
    private fun cleanupStaleUploadCacheAsync() {
        val uploadDir = File(cacheDir, "sftp_uploads")
        ioExecutor.execute {
            if (!uploadDir.exists() || !uploadDir.isDirectory) {
                return@execute
            }

            val cutoffMs = System.currentTimeMillis() - 24L * 60L * 60L * 1000L
            uploadDir.listFiles()?.forEach { file ->
                if (file.isFile && file.lastModified() < cutoffMs) {
                    file.delete()
                }
            }
        }
    }

    /**
     * 配置 Flutter 引擎并注册原生方法通道
     */
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            privacyChannelName,
        ).setMethodCallHandler { call, result ->
            if (call.method == "setSecureWindow") {
                val enabled = call.argument<Boolean>("enabled") ?: false
                runOnUiThread {
                    if (enabled) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            documentPickerChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickJsonFile" -> launchDocumentPicker(
                    result = result,
                    requestCode = pickJsonRequestCode,
                    mimeTypes = arrayOf("application/json", "text/plain"),
                    preferDownloadsSubdir = true,
                )

                "pickTextFile" -> launchDocumentPicker(
                    result = result,
                    requestCode = pickTextRequestCode,
                    mimeTypes = null,
                    preferDownloadsSubdir = false,
                )

                "pickFileToCache" -> launchDocumentPicker(
                    result = result,
                    requestCode = pickUploadFileRequestCode,
                    mimeTypes = null,
                    preferDownloadsSubdir = false,
                )

                "saveTextToDownloads" -> {
                    val fileName = call.argument<String>("fileName") ?: "pi-cloud-export.txt"
                    val content = call.argument<String>("content")
                    val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                    if (content == null) {
                        result.error("INVALID_ARGS", "Missing text content to save.", null)
                    } else {
                        handleSaveToDownloads(
                            result = result,
                            fileName = fileName,
                            mimeType = mimeType,
                            textContent = content,
                            sourcePath = null,
                        )
                    }
                }

                "saveFileToDownloads" -> {
                    val fileName = call.argument<String>("fileName") ?: "pi-cloud-download"
                    val sourcePath = call.argument<String>("sourcePath")
                    val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                    if (sourcePath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing source file path to save.", null)
                    } else {
                        handleSaveToDownloads(
                            result = result,
                            fileName = fileName,
                            mimeType = mimeType,
                            textContent = null,
                            sourcePath = sourcePath,
                        )
                    }
                }

                "shareContentUri" -> {
                    val uriString = call.argument<String>("uri")
                    val mimeType = call.argument<String>("mimeType") ?: "*/*"
                    val text = call.argument<String>("text")
                    if (uriString.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Missing content URI to share.", null)
                    } else {
                        handleShareContentUri(
                            uriString = uriString,
                            mimeType = mimeType,
                            text = text,
                            result = result,
                        )
                    }
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            profileCryptoChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "encryptJson" -> handleEncryptProfileJson(call.arguments, result)
                "decryptJson" -> handleDecryptProfileJson(call.arguments, result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            networkInfoChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getLinkDetails" -> handleGetNetworkLinkDetails(result)
                else -> result.notImplemented()
            }
        }

        val imeChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            imeInsetsChannelName,
        )
        imeInsetsMethodChannel = imeChannel
        imeChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getState" -> {
                    val supported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
                    if (supported) {
                        runOnUiThread {
                            installImeInsetsCallbackIfSupported()
                        }
                    }
                    val currentPx = currentRootImeBottomPx()
                    if (supported) {
                        lastCommittedImeBottomPx = currentPx
                    }
                    result.success(
                        mapOf(
                            "supported" to supported,
                            "insetPx" to currentPx,
                        ),
                    )
                }

                else -> result.notImplemented()
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            runOnUiThread {
                installImeInsetsCallbackIfSupported()
            }
        }

        val keepAliveChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            keepAliveChannelName,
        )
        keepAliveMethodChannel = keepAliveChannel
        keepAliveChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "requestNotificationPermission" -> handleRequestNotificationPermission(result)

                "startOrUpdate" -> {
                    val sessionCount = call.argument<Int>("sessionCount") ?: 0
                    val tunnelCount = call.argument<Int>("tunnelCount") ?: 0
                    val title = call.argument<String>("title")
                    val text = call.argument<String>("text")
                    val disconnectLabel = call.argument<String>("disconnectLabel")
                    val channelName = call.argument<String>("channelName")
                    val channelDesc = call.argument<String>("channelDesc")
                    KeepAliveService.startOrUpdate(
                        context = this,
                        sessionCount = sessionCount,
                        tunnelCount = tunnelCount,
                        title = title,
                        text = text,
                        disconnectLabel = disconnectLabel,
                        channelName = channelName,
                        channelDesc = channelDesc,
                    )
                    result.success(null)
                }

                "stop" -> {
                    KeepAliveService.stop(this)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * 读取当前窗口根视图上生效的输入法底部高度（物理像素）
     */
    private fun currentRootImeBottomPx(): Int {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return 0
        }

        val rootInsets = window.decorView.rootWindowInsets ?: return 0
        return rootInsets.getInsets(WindowInsets.Type.ime()).bottom.coerceAtLeast(0)
    }

    /**
     * 在 Android 11+ 上向 `decorView` 安装非侵入式输入法动画监听，实现收起首帧恢复与弹出到位单次提交
     */
    private fun installImeInsetsCallbackIfSupported() {
        if (imeCallbackInstalled || Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return
        }

        imeCallbackInstalled = true
        val decorView = window.decorView
        lastCommittedImeBottomPx = currentRootImeBottomPx()

        // 转发全部系统插槽给子树，仅记录动画目标高度并在无动画的高度切换时同步
        decorView.setOnApplyWindowInsetsListener { view, insets ->
            val imeBottomPx = insets.getInsets(WindowInsets.Type.ime()).bottom.coerceAtLeast(0)
            if (imeAnimationActive) {
                pendingTargetImeBottomPx = imeBottomPx
            } else {
                commitImeInsetPx(imeBottomPx)
            }
            view.onApplyWindowInsets(insets)
        }

        // 使用 CONTINUE_ON_SUBTREE 保持 FlutterView 自带 ImeSyncDeferringInsetsCallback 行为不受影响
        decorView.setWindowInsetsAnimationCallback(
            object : WindowInsetsAnimation.Callback(DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                override fun onPrepare(animation: WindowInsetsAnimation) {
                    if ((animation.typeMask and WindowInsets.Type.ime()) == 0) {
                        return
                    }

                    imeAnimationActive = true
                    imeAnimationCommitted = false
                    pendingTargetImeBottomPx = currentRootImeBottomPx()
                }

                override fun onStart(
                    animation: WindowInsetsAnimation,
                    bounds: WindowInsetsAnimation.Bounds,
                ): WindowInsetsAnimation.Bounds {
                    if ((animation.typeMask and WindowInsets.Type.ime()) == 0) {
                        return bounds
                    }

                    val targetBottomPx = pendingTargetImeBottomPx.coerceAtLeast(0)
                    val baselinePx = lastCommittedImeBottomPx.coerceAtLeast(0)
                    imeTargetBottomPx = targetBottomPx

                    // 键盘收起或变矮时趁键盘仍遮挡底部立即恢复更大视口，消除收起白缝与逐帧重排
                    if (targetBottomPx <= baselinePx) {
                        imeIsExpanding = false
                        imeAnimationCommitted = true
                        commitImeInsetPx(targetBottomPx)
                    } else {
                        imeIsExpanding = true
                        imeAnimationCommitted = false
                    }
                    return bounds
                }

                override fun onProgress(
                    insets: WindowInsets,
                    runningAnimations: MutableList<WindowInsetsAnimation>,
                ): WindowInsets {
                    if (!imeAnimationActive || imeAnimationCommitted || !imeIsExpanding) {
                        return insets
                    }

                    // 键盘弹出接近到位（距终态不足 16dp）时单次提交目标高度，跳过阻尼弹簧尾帧死等
                    val currentBottomPx =
                        insets.getInsets(WindowInsets.Type.ime()).bottom.coerceAtLeast(0)
                    val settleTolerancePx = (16f * resources.displayMetrics.density).toInt()
                    val commitThresholdPx = (imeTargetBottomPx - settleTolerancePx).coerceAtLeast(0)
                    if (currentBottomPx >= commitThresholdPx) {
                        imeAnimationCommitted = true
                        commitImeInsetPx(imeTargetBottomPx)
                    }
                    return insets
                }

                override fun onEnd(animation: WindowInsetsAnimation) {
                    if ((animation.typeMask and WindowInsets.Type.ime()) == 0) {
                        return
                    }

                    imeAnimationActive = false
                    imeAnimationCommitted = false
                    imeIsExpanding = false
                    imeTargetBottomPx = 0
                    commitImeInsetPx(currentRootImeBottomPx())
                }
            },
        )
    }

    /**
     * 去重后将已定型的输入法底部物理像素高度推送给 Flutter 层
     */
    private fun commitImeInsetPx(bottomPx: Int) {
        val normalizedPx = bottomPx.coerceAtLeast(0)
        if (normalizedPx == lastCommittedImeBottomPx) {
            return
        }

        lastCommittedImeBottomPx = normalizedPx
        imeInsetsMethodChannel?.invokeMethod(
            "onImeInsetCommitted",
            mapOf("insetPx" to normalizedPx),
        )
    }

    /**
     * 通过系统 ConnectivityManager 读取各活跃网络接口的默认网关与 DNS 服务器信息
     */
    private fun handleGetNetworkLinkDetails(result: MethodChannel.Result) {
        try {
            val connectivityManager =
                getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            if (connectivityManager == null) {
                result.success(emptyMap<String, Any>())
                return
            }

            // 合并系统当前默认网络与全部活跃网络，确保默认网络在 API 31+ 下始终包含
            val activeNetwork = connectivityManager.activeNetwork
            val networks = LinkedHashSet<Network>()
            if (activeNetwork != null) {
                networks.add(activeNetwork)
            }
            @Suppress("DEPRECATION")
            val allNetworks = connectivityManager.allNetworks
            for (network in allNetworks) {
                networks.add(network)
            }

            // 逐个网络提取接口名称、默认路由网关及 DNS 列表
            val detailsByInterface = LinkedHashMap<String, Map<String, Any?>>()
            for (network in networks) {
                val linkProperties = connectivityManager.getLinkProperties(network) ?: continue
                val interfaceName = linkProperties.interfaceName?.trim()
                if (interfaceName.isNullOrEmpty()) {
                    continue
                }

                val isActiveDefault = network == activeNetwork
                var ipv4Gateway: String? = null
                var fallbackIpv4Gateway: String? = null
                var ipv6Gateway: String? = null
                var fallbackIpv6Gateway: String? = null

                for (route in linkProperties.routes) {
                    val gateway = route.gateway ?: continue
                    if (gateway.isAnyLocalAddress) {
                        continue
                    }

                    val rawHost = gateway.hostAddress?.substringBefore('%')?.trim()
                    if (rawHost.isNullOrEmpty()) {
                        continue
                    }

                    if (gateway is Inet4Address) {
                        if (route.isDefaultRoute && ipv4Gateway == null) {
                            ipv4Gateway = rawHost
                        } else if (fallbackIpv4Gateway == null) {
                            fallbackIpv4Gateway = rawHost
                        }
                    } else if (gateway is Inet6Address) {
                        if (route.isDefaultRoute && ipv6Gateway == null) {
                            ipv6Gateway = rawHost
                        } else if (fallbackIpv6Gateway == null) {
                            fallbackIpv6Gateway = rawHost
                        }
                    }
                }

                val resolvedIpv4Gateway = ipv4Gateway ?: fallbackIpv4Gateway
                val resolvedIpv6Gateway = ipv6Gateway ?: fallbackIpv6Gateway

                val ipv4Dns = ArrayList<String>()
                val ipv6Dns = ArrayList<String>()
                for (dns in linkProperties.dnsServers) {
                    val rawDns = dns.hostAddress?.substringBefore('%')?.trim()
                    if (rawDns.isNullOrEmpty()) {
                        continue
                    }

                    if (dns is Inet4Address) {
                        if (!ipv4Dns.contains(rawDns)) {
                            ipv4Dns.add(rawDns)
                        }
                    } else if (!ipv6Dns.contains(rawDns)) {
                        ipv6Dns.add(rawDns)
                    }
                }

                val dnsServers = ArrayList<String>(ipv4Dns.size + ipv6Dns.size).apply {
                    addAll(ipv4Dns)
                    addAll(ipv6Dns)
                }

                val existing = detailsByInterface[interfaceName]
                val existingIsDefault = (existing?.get("isActiveDefault") as? Boolean) == true
                val existingHasIpv4Gateway =
                    !(existing?.get("ipv4Gateway") as? String).isNullOrEmpty()

                if (
                    existing == null ||
                    (isActiveDefault && !existingIsDefault) ||
                    (!existingHasIpv4Gateway && !resolvedIpv4Gateway.isNullOrEmpty())
                ) {
                    detailsByInterface[interfaceName] = mapOf(
                        "interfaceName" to interfaceName,
                        "ipv4Gateway" to resolvedIpv4Gateway,
                        "ipv6Gateway" to resolvedIpv6Gateway,
                        "dnsServers" to dnsServers,
                        "isActiveDefault" to isActiveDefault,
                    )
                }
            }

            result.success(detailsByInterface)
        } catch (error: Exception) {
            result.error("NETWORK_INFO_FAILED", error.message, null)
        }
    }

    /**
     * 在 Android 13+ 上动态申请通知权限以展示前台保活通知
     */
    private fun handleRequestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }

        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS,
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }

        if (pendingNotificationPermissionResult != null) {
            result.success(false)
            return
        }

        pendingNotificationPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            notificationPermissionRequestCode,
        )
    }

    /**
     * 接收系统运行时权限授权结果
     */
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == notificationPermissionRequestCode) {
            val callback = pendingNotificationPermissionResult
            pendingNotificationPermissionResult = null
            val granted =
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            callback?.success(granted)
            return
        }

        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    /**
     * 构造指向系统外部存储 `Download/PiCloud` 的 SAF 初始定位 URI
     */
    private fun buildDefaultDownloadsInitialUri(): Uri {
        return DocumentsContract.buildDocumentUri(
            "com.android.externalstorage.documents",
            "primary:$defaultDownloadRelativePath",
        )
    }

    /**
     * 过滤文件名中的路径分隔符与系统保留字符，确保写入安全文件名
     */
    private fun sanitizeFileName(rawName: String): String {
        val cleaned = rawName.trim().replace(Regex("""[\\/:*?"<>|]"""), "_")
        return if (cleaned.isEmpty()) "pi-cloud-export" else cleaned
    }

    /**
     * 启动系统 SAF 文档选择器
     */
    private fun launchDocumentPicker(
        result: MethodChannel.Result,
        requestCode: Int,
        mimeTypes: Array<String>?,
        preferDownloadsSubdir: Boolean,
    ) {
        if (pendingPickerResult != null) {
            result.error("PICKER_BUSY", "Document picker is already open.", null)
            return
        }

        pendingPickerResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            if (mimeTypes != null) {
                putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
            }
            if (preferDownloadsSubdir && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                putExtra(DocumentsContract.EXTRA_INITIAL_URI, buildDefaultDownloadsInitialUri())
            }
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, requestCode)
    }

    /**
     * 将文本或本地缓存文件保存到默认下载目录 `Download/PiCloud`
     *
     * Android 10+（API 29+）使用 `MediaStore.Downloads` 原子写入且无需额外存储权限；
     * Android 7-9 回退至系统 SAF `ACTION_CREATE_DOCUMENT`。
     */
    private fun handleSaveToDownloads(
        result: MethodChannel.Result,
        fileName: String,
        mimeType: String,
        textContent: String?,
        sourcePath: String?,
    ) {
        val safeName = sanitizeFileName(fileName)
        val resolvedMime = mimeType.ifBlank { "application/octet-stream" }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            launchDocumentCreator(
                result = result,
                fileName = safeName,
                mimeType = resolvedMime,
                textContent = textContent,
                sourcePath = sourcePath,
            )
            return
        }

        ioExecutor.execute {
            var insertedUri: Uri? = null
            try {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
                    put(MediaStore.MediaColumns.MIME_TYPE, resolvedMime)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, defaultDownloadRelativePath)
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IllegalStateException("Failed to create MediaStore download entry.")
                insertedUri = uri

                contentResolver.openOutputStream(uri, "wt")?.use { output ->
                    if (textContent != null) {
                        output.write(textContent.toByteArray(Charsets.UTF_8))
                    } else if (sourcePath != null) {
                        val sourceFile = File(sourcePath)
                        if (!sourceFile.exists() || !sourceFile.isFile) {
                            throw IllegalStateException("Source file does not exist.")
                        }
                        FileInputStream(sourceFile).use { input ->
                            val buffer = ByteArray(64 * 1024)
                            while (true) {
                                val count = input.read(buffer)
                                if (count <= 0) {
                                    break
                                }
                                output.write(buffer, 0, count)
                            }
                        }
                    } else {
                        throw IllegalStateException("Missing payload to write.")
                    }
                    output.flush()
                } ?: throw IllegalStateException("Cannot open MediaStore output stream.")

                val publishValues = ContentValues().apply {
                    put(MediaStore.MediaColumns.IS_PENDING, 0)
                }
                contentResolver.update(uri, publishValues, null, null)

                val finalName = resolveDisplayName(uri)
                val payload = mapOf(
                    "displayName" to finalName,
                    "relativePath" to "$defaultDownloadRelativePath/$finalName",
                    "uri" to uri.toString(),
                    "mimeType" to resolvedMime,
                )
                runOnUiThread { result.success(payload) }
            } catch (error: Exception) {
                if (insertedUri != null) {
                    try {
                        contentResolver.delete(insertedUri, null, null)
                    } catch (_: Exception) {
                        // 忽略失败占位记录清理异常
                    }
                }
                runOnUiThread { result.error("SAVE_FAILED", error.message, null) }
            }
        }
    }

    /**
     * 启动系统 SAF 文档保存界面（供 Android 7-9 写入文本或本地缓存文件）
     */
    private fun launchDocumentCreator(
        result: MethodChannel.Result,
        fileName: String,
        mimeType: String,
        textContent: String?,
        sourcePath: String?,
    ) {
        if (pendingPickerResult != null) {
            result.error("PICKER_BUSY", "Document picker is already open.", null)
            return
        }

        pendingPickerResult = result
        pendingSaveTextContent = textContent
        pendingSaveSourcePath = sourcePath
        pendingSaveMimeType = mimeType
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, fileName)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                putExtra(DocumentsContract.EXTRA_INITIAL_URI, buildDefaultDownloadsInitialUri())
            }
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, saveDocumentRequestCode)
    }

    /**
     * 通过系统分享面板分享已落盘的 `content://` 文件 URI，避免重复拷贝临时文件
     */
    private fun handleShareContentUri(
        uriString: String,
        mimeType: String,
        text: String?,
        result: MethodChannel.Result,
    ) {
        try {
            val targetUri = Uri.parse(uriString)
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType.ifBlank { "*/*" }
                putExtra(Intent.EXTRA_STREAM, targetUri)
                if (!text.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_TEXT, text)
                }
                clipData = ClipData.newRawUri(null, targetUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            val chooser = Intent.createChooser(sendIntent, null).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            result.success(null)
        } catch (error: Exception) {
            result.error("SHARE_FAILED", error.message, null)
        }
    }

    /**
     * 在后台线程使用 PBKDF2-HMAC-SHA256 与 AES-256-GCM 加密配置凭据 JSON
     */
    private fun handleEncryptProfileJson(arguments: Any?, result: MethodChannel.Result) {
        val args = arguments as? Map<*, *>
        val plaintext = args?.get("plaintext") as? String
        val passphrase = args?.get("passphrase") as? String
        val iterations = (args?.get("iterations") as? Number)?.toInt() ?: 120000
        if (plaintext.isNullOrEmpty() || passphrase.isNullOrEmpty() || iterations < 10000) {
            result.error("INVALID_ARGS", "Invalid encryption arguments.", null)
            return
        }

        ioExecutor.execute {
            try {
                val random = SecureRandom()
                val salt = ByteArray(16)
                val iv = ByteArray(12)
                random.nextBytes(salt)
                random.nextBytes(iv)

                val keyBytes = derivePbkdf2Sha256Key(
                    passphrase = passphrase,
                    salt = salt,
                    iterations = iterations,
                    keyLengthBytes = 32,
                )
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(
                    Cipher.ENCRYPT_MODE,
                    SecretKeySpec(keyBytes, "AES"),
                    GCMParameterSpec(128, iv),
                )
                val encryptedBytes = cipher.doFinal(plaintext.toByteArray(Charsets.UTF_8))
                val payload = mapOf(
                    "encrypted" to true,
                    "kdf" to "PBKDF2-HMAC-SHA256",
                    "iterations" to iterations,
                    "cipher" to "AES-256-GCM",
                    "salt" to Base64.encodeToString(salt, Base64.NO_WRAP),
                    "iv" to Base64.encodeToString(iv, Base64.NO_WRAP),
                    "ciphertext" to Base64.encodeToString(encryptedBytes, Base64.NO_WRAP),
                )
                runOnUiThread { result.success(payload) }
            } catch (error: Exception) {
                runOnUiThread { result.error("CRYPTO_FAILED", error.message, null) }
            }
        }
    }

    /**
     * 在后台线程使用 PBKDF2-HMAC-SHA256 与 AES-256-GCM 解密配置凭据 JSON
     */
    private fun handleDecryptProfileJson(arguments: Any?, result: MethodChannel.Result) {
        val args = arguments as? Map<*, *>
        val passphrase = args?.get("passphrase") as? String
        val iterations = (args?.get("iterations") as? Number)?.toInt() ?: 0
        val saltBase64 = args?.get("salt") as? String
        val ivBase64 = args?.get("iv") as? String
        val ciphertextBase64 = args?.get("ciphertext") as? String
        if (
            passphrase.isNullOrEmpty() ||
            iterations < 10000 ||
            saltBase64.isNullOrEmpty() ||
            ivBase64.isNullOrEmpty() ||
            ciphertextBase64.isNullOrEmpty()
        ) {
            result.error("INVALID_PASSPHRASE", "Invalid encrypted credentials envelope.", null)
            return
        }

        ioExecutor.execute {
            try {
                val salt = Base64.decode(saltBase64, Base64.DEFAULT)
                val iv = Base64.decode(ivBase64, Base64.DEFAULT)
                val ciphertext = Base64.decode(ciphertextBase64, Base64.DEFAULT)
                val keyBytes = derivePbkdf2Sha256Key(
                    passphrase = passphrase,
                    salt = salt,
                    iterations = iterations,
                    keyLengthBytes = 32,
                )
                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(
                    Cipher.DECRYPT_MODE,
                    SecretKeySpec(keyBytes, "AES"),
                    GCMParameterSpec(128, iv),
                )
                val plainBytes = cipher.doFinal(ciphertext)
                val plainText = String(plainBytes, Charsets.UTF_8)
                runOnUiThread { result.success(plainText) }
            } catch (_: AEADBadTagException) {
                runOnUiThread {
                    result.error("INVALID_PASSPHRASE", "Passphrase mismatch or corrupted ciphertext.", null)
                }
            } catch (_: IllegalArgumentException) {
                runOnUiThread {
                    result.error("INVALID_PASSPHRASE", "Malformed Base64 payload.", null)
                }
            } catch (error: Exception) {
                runOnUiThread { result.error("CRYPTO_FAILED", error.message, null) }
            }
        }
    }

    /**
     * 通过 PBKDF2-HMAC-SHA256 派生定长对称密钥（API 26+ 使用原生 SecretKeyFactory，API 24-25 使用标准 RFC 2898 实现）
     */
    private fun derivePbkdf2Sha256Key(
        passphrase: String,
        salt: ByteArray,
        iterations: Int,
        keyLengthBytes: Int,
    ): ByteArray {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val spec = PBEKeySpec(passphrase.toCharArray(), salt, iterations, keyLengthBytes * 8)
            return SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        }

        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(passphrase.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        val hashLen = mac.macLength
        val blockCount = (keyLengthBytes + hashLen - 1) / hashLen
        val output = ByteArray(blockCount * hashLen)
        val intBlock = ByteArray(4)
        for (block in 1..blockCount) {
            intBlock[0] = (block ushr 24).toByte()
            intBlock[1] = (block ushr 16).toByte()
            intBlock[2] = (block ushr 8).toByte()
            intBlock[3] = block.toByte()

            mac.reset()
            mac.update(salt)
            var u = mac.doFinal(intBlock)
            val t = u.copyOf()
            for (i in 1 until iterations) {
                mac.reset()
                u = mac.doFinal(u)
                for (j in t.indices) {
                    t[j] = (t[j].toInt() xor u[j].toInt()).toByte()
                }
            }
            System.arraycopy(t, 0, output, (block - 1) * hashLen, hashLen)
        }
        return output.copyOf(keyLengthBytes)
    }

    /**
     * 接收系统文件选择器返回并按请求类型读取文本、流式拷贝至临时缓存或写出目标文件
     */
    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        val isHandledRequest =
            requestCode == pickJsonRequestCode ||
                requestCode == pickTextRequestCode ||
                requestCode == pickUploadFileRequestCode ||
                requestCode == saveDocumentRequestCode
        if (!isHandledRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val callback = pendingPickerResult
        pendingPickerResult = null
        val saveText = pendingSaveTextContent
        pendingSaveTextContent = null
        val saveSourcePath = pendingSaveSourcePath
        pendingSaveSourcePath = null
        val saveMimeType = pendingSaveMimeType
        pendingSaveMimeType = "application/octet-stream"
        if (callback == null) {
            return
        }

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            callback.success(null)
            return
        }

        ioExecutor.execute {
            try {
                if (requestCode == saveDocumentRequestCode) {
                    contentResolver.openOutputStream(uri, "wt")?.use { output ->
                        if (saveText != null) {
                            output.write(saveText.toByteArray(Charsets.UTF_8))
                        } else if (saveSourcePath != null) {
                            val sourceFile = File(saveSourcePath)
                            if (!sourceFile.exists() || !sourceFile.isFile) {
                                throw IllegalStateException("Source file does not exist.")
                            }
                            FileInputStream(sourceFile).use { input ->
                                val buffer = ByteArray(64 * 1024)
                                while (true) {
                                    val count = input.read(buffer)
                                    if (count <= 0) {
                                        break
                                    }
                                    output.write(buffer, 0, count)
                                }
                            }
                        } else {
                            throw IllegalStateException("Missing payload to write.")
                        }
                        output.flush()
                    } ?: throw IllegalStateException("Cannot open output stream for selected file.")
                    val displayName = resolveDisplayName(uri)
                    val payload = mapOf(
                        "displayName" to displayName,
                        "relativePath" to displayName,
                        "uri" to uri.toString(),
                        "mimeType" to saveMimeType,
                    )
                    runOnUiThread { callback.success(payload) }
                } else if (requestCode == pickUploadFileRequestCode) {
                    val cached = copyUriToCacheFile(uri)
                    runOnUiThread { callback.success(cached) }
                } else {
                    val text = contentResolver.openInputStream(uri)?.bufferedReader(Charsets.UTF_8)
                        ?.use { it.readText() }
                    runOnUiThread { callback.success(text) }
                }
            } catch (error: Exception) {
                val errorCode = if (requestCode == saveDocumentRequestCode) "SAVE_FAILED" else "READ_FAILED"
                runOnUiThread { callback.error(errorCode, error.message, null) }
            }
        }
    }

    /**
     * 将 SAF 选中的内容流式拷贝到应用临时缓存目录，避免通过 Binder 直接传递大文件字节数组
     */
    private fun copyUriToCacheFile(uri: Uri): Map<String, Any> {
        val displayName = resolveDisplayName(uri)
        val safeName = displayName.replace(Regex("""[\\/:*?"<>|]"""), "_")
        val uploadDir = File(cacheDir, "sftp_uploads")
        if (!uploadDir.exists()) {
            uploadDir.mkdirs()
        }

        val targetFile = File(uploadDir, "${System.currentTimeMillis()}_$safeName")
        var totalBytes = 0L
        try {
            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(targetFile).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        val count = input.read(buffer)
                        if (count <= 0) {
                            break
                        }
                        output.write(buffer, 0, count)
                        totalBytes += count
                    }
                }
            } ?: throw IllegalStateException("Cannot open input stream for selected file.")
        } catch (error: Exception) {
            if (targetFile.exists()) {
                targetFile.delete()
            }
            throw error
        }

        return mapOf(
            "path" to targetFile.absolutePath,
            "name" to safeName,
            "size" to totalBytes,
        )
    }

    /**
     * 从 ContentResolver 查询 SAF 选中文件的原始文件名
     */
    private fun resolveDisplayName(uri: Uri): String {
        contentResolver.query(
            uri,
            arrayOf(OpenableColumns.DISPLAY_NAME),
            null,
            null,
            null,
        )?.use { cursor ->
            if (cursor.moveToFirst()) {
                val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (index >= 0) {
                    val name = cursor.getString(index)
                    if (!name.isNullOrBlank()) {
                        return name
                    }
                }
            }
        }

        return uri.lastPathSegment ?: "upload_${System.currentTimeMillis()}"
    }
}
