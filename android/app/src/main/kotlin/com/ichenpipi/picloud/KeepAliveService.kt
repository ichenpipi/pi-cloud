package com.ichenpipi.picloud

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.core.app.NotificationCompat

/**
 * 后台保活前台服务
 *
 * 在存在活跃后台连接（如 SSH 会话或本地端口转发隧道）时挂起低打扰常驻通知，
 * 降低系统后台休眠导致的连接中断概率，并提供通知栏一键断开入口。
 */
class KeepAliveService : Service() {
    companion object {
        /** 通知渠道唯一 ID（保留既有标识以兼容已安装设备的系统通知渠道配置） */
        const val CHANNEL_ID = "pi_cloud_ssh_keepalive"

        /** 前台服务通知 ID */
        const val NOTIFICATION_ID = 7021

        /** 前台保活通知品牌强调色（晴空蓝） */
        const val NOTIFICATION_ACCENT_COLOR = 0xFF0EA5E9.toInt()

        /** 启动或刷新通知文案动作 */
        const val ACTION_START_OR_UPDATE = "com.ichenpipi.picloud.action.KEEPALIVE_UPDATE"

        /** 停止保活服务动作 */
        const val ACTION_STOP = "com.ichenpipi.picloud.action.KEEPALIVE_STOP"

        /** 通知栏「全部断开」快捷动作 */
        const val ACTION_DISCONNECT_ALL = "com.ichenpipi.picloud.action.KEEPALIVE_DISCONNECT_ALL"

        /** 广播给宿主 Activity 的断开指令动作 */
        const val BROADCAST_DISCONNECT_ALL = "com.ichenpipi.picloud.broadcast.DISCONNECT_ALL"

        /** 活跃 SSH 会话数量参数键 */
        const val EXTRA_SESSION_COUNT = "sessionCount"

        /** 活跃端口转发隧道数量参数键 */
        const val EXTRA_TUNNEL_COUNT = "tunnelCount"

        /** 通知标题本地化文本参数键 */
        const val EXTRA_TITLE = "title"

        /** 通知正文本地化文本参数键 */
        const val EXTRA_TEXT = "text"

        /** 断开按钮本地化文本参数键 */
        const val EXTRA_DISCONNECT_LABEL = "disconnectLabel"

        /** 通知渠道名称本地化文本参数键 */
        const val EXTRA_CHANNEL_NAME = "channelName"

        /** 通知渠道说明本地化文本参数键 */
        const val EXTRA_CHANNEL_DESC = "channelDesc"

        /** 启动或刷新前台保活服务 */
        fun startOrUpdate(
            context: Context,
            sessionCount: Int,
            tunnelCount: Int,
            title: String? = null,
            text: String? = null,
            disconnectLabel: String? = null,
            channelName: String? = null,
            channelDesc: String? = null,
        ) {
            val intent = Intent(context, KeepAliveService::class.java).apply {
                action = ACTION_START_OR_UPDATE
                putExtra(EXTRA_SESSION_COUNT, sessionCount)
                putExtra(EXTRA_TUNNEL_COUNT, tunnelCount)
                if (!title.isNullOrBlank()) {
                    putExtra(EXTRA_TITLE, title)
                }
                if (!text.isNullOrBlank()) {
                    putExtra(EXTRA_TEXT, text)
                }
                if (!disconnectLabel.isNullOrBlank()) {
                    putExtra(EXTRA_DISCONNECT_LABEL, disconnectLabel)
                }
                if (!channelName.isNullOrBlank()) {
                    putExtra(EXTRA_CHANNEL_NAME, channelName)
                }
                if (!channelDesc.isNullOrBlank()) {
                    putExtra(EXTRA_CHANNEL_DESC, channelDesc)
                }
            }
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
            } catch (error: Exception) {
                Log.w("KeepAliveService", "Failed to start foreground keep-alive service.", error)
            }
        }

        /** 停止前台保活服务 */
        fun stop(context: Context) {
            val intent = Intent(context, KeepAliveService::class.java).apply {
                action = ACTION_STOP
            }
            context.stopService(intent)
        }
    }

    /** 绑定接口不使用，返回空 */
    override fun onBind(intent: Intent?): IBinder? = null

    /** 创建通知渠道 */
    override fun onCreate() {
        super.onCreate()
        ensureNotificationChannel()
    }

    /** 处理服务启动、通知内容更新与通知栏断开指令 */
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action
        if (action == ACTION_STOP) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        if (action == ACTION_DISCONNECT_ALL) {
            val broadcast = Intent(BROADCAST_DISCONNECT_ALL).apply {
                setPackage(packageName)
            }
            sendBroadcast(broadcast)
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        val sessionCount = intent?.getIntExtra(EXTRA_SESSION_COUNT, 0) ?: 0
        val tunnelCount = intent?.getIntExtra(EXTRA_TUNNEL_COUNT, 0) ?: 0
        val title = intent?.getStringExtra(EXTRA_TITLE)
        val text = intent?.getStringExtra(EXTRA_TEXT)
        val disconnectLabel = intent?.getStringExtra(EXTRA_DISCONNECT_LABEL)
        val channelName = intent?.getStringExtra(EXTRA_CHANNEL_NAME)
        val channelDesc = intent?.getStringExtra(EXTRA_CHANNEL_DESC)
        ensureNotificationChannel(channelName = channelName, channelDesc = channelDesc)
        val notification = buildNotification(
            sessionCount = sessionCount,
            tunnelCount = tunnelCount,
            title = title,
            text = text,
            disconnectLabel = disconnectLabel,
        )

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC,
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (error: Exception) {
            Log.w("KeepAliveService", "Foreground promotion rejected by system.", error)
            stopSelf()
            return START_NOT_STICKY
        }

        return START_NOT_STICKY
    }

    /** 处理 Android 15+ dataSync 前台服务系统时长上限回调，安全降级停止服务 */
    override fun onTimeout(startId: Int, fgsType: Int) {
        Log.w("KeepAliveService", "Foreground dataSync service timed out; stopping safely.")
        stopForegroundCompat()
        stopSelf()
    }

    /** 构建低打扰常驻保活通知 */
    private fun buildNotification(
        sessionCount: Int,
        tunnelCount: Int,
        title: String? = null,
        text: String? = null,
        disconnectLabel: String? = null,
    ): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            flags = (
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
        }
        val contentPendingIntent = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val disconnectIntent = Intent(this, KeepAliveService::class.java).apply {
            action = ACTION_DISCONNECT_ALL
        }
        val disconnectPendingIntent = PendingIntent.getService(
            this,
            1,
            disconnectIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val resolvedText = if (!text.isNullOrBlank()) {
            text
        } else {
            val parts = mutableListOf<String>()
            if (sessionCount > 0) {
                val label = if (sessionCount == 1) {
                    "1 SSH session"
                } else {
                    "$sessionCount SSH sessions"
                }
                parts.add(label)
            }
            if (tunnelCount > 0) {
                val label = if (tunnelCount == 1) {
                    "1 tunnel"
                } else {
                    "$tunnelCount tunnels"
                }
                parts.add(label)
            }
            if (parts.isEmpty()) {
                "Keeping connections active"
            } else {
                parts.joinToString(", ")
            }
        }

        val resolvedTitle = if (!title.isNullOrBlank()) {
            title
        } else {
            "Pi Cloud Running"
        }

        val resolvedDisconnectLabel = if (!disconnectLabel.isNullOrBlank()) {
            disconnectLabel
        } else {
            "Disconnect All"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_pi_cloud)
            .setColor(NOTIFICATION_ACCENT_COLOR)
            .setContentTitle(resolvedTitle)
            .setContentText(resolvedText)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(contentPendingIntent)
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                resolvedDisconnectLabel,
                disconnectPendingIntent,
            )
            .build()
    }

    /** 确保 Android 8.0+ 存在低优先级通知渠道，并按当前应用语言同步渠道标题与说明 */
    private fun ensureNotificationChannel(
        channelName: String? = null,
        channelDesc: String? = null,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return
        }

        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null && channelName.isNullOrBlank() && channelDesc.isNullOrBlank()) {
            return
        }

        val resolvedName = if (!channelName.isNullOrBlank()) {
            channelName
        } else {
            existing?.name?.toString() ?: "Background Keep-Alive"
        }
        val resolvedDesc = if (!channelDesc.isNullOrBlank()) {
            channelDesc
        } else {
            existing?.description ?: "Keeps active SSH sessions and port tunnels alive in the background"
        }

        val channel = NotificationChannel(
            CHANNEL_ID,
            resolvedName,
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = resolvedDesc
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    /** 兼容各 Android 版本退出前台通知状态 */
    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }
}
