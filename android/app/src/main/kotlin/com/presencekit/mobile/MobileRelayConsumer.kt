package com.presencekit.mobile

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Person
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.drawable.Icon
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject
import java.io.BufferedReader
import java.io.File
import java.io.IOException
import java.io.InputStreamReader
import java.net.ConnectException
import java.net.HttpURLConnection
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import java.net.URL
import java.util.concurrent.atomic.AtomicInteger



    internal fun MobileNotificationService.runRelayIfIdle() {
        if (!running || relayInFlight) return
        relayInFlight = true
        Thread {
            var retryDelayMs = initialRetryDelayMs
            try {
                while (running) {
                    val config = relayConfig()
                    if (config == null) {
                        schedulePollingFallback("relay configuration unavailable")
                        running = false
                        if (foregroundStarted && !FcmPush.foreground) runOneShotPoll(0)
                        return@Thread
                    }
                    activatePollingFallbackIfThresholdReached()
                    val attemptedNetwork = networkGeneration.get()
                    try {
                        connectAndReadRelay(config)
                        retryDelayMs = initialRetryDelayMs
                    } catch (error: Exception) {
                        if (!running) break
                        val wasConnected = consumerSource == MobileNotificationService.ConsumerSource.RELAY
                        markRelayDisconnected()
                        if (wasConnected) retryDelayMs = initialRetryDelayMs
                        val reason = readableRelayError(error)
                        recordRelayStatus(
                            if (fallbackPollScheduled) "fallback_poll" else "reconnecting",
                            reason,
                        )
                        if (reason.startsWith("subscription failed")) {
                            schedulePollingFallback(reason)
                        } else {
                            activatePollingFallbackIfThresholdReached()
                        }
                        Log.w(tag, "relay subscription failed: $reason")
                        waitForRetry(retryDelayMs, attemptedNetwork)
                        retryDelayMs = (retryDelayMs * 2).coerceAtMost(maximumRetryDelayMs)
                    }
                }
            } finally {
                relayInFlight = false
                if (running && !FcmPush.foreground && foregroundStarted) runRelayIfIdle()
            }
        }.apply {
            name = "companion-mobile-relay"
            start()
        }
    }

    internal fun MobileNotificationService.connectAndReadRelay(config: MobileNotificationService.RelayConfig) {
        if (!RelayLeaseManager.current(config)) return
        if (config.managed && !RelayLeaseContract.publicDestination(config.baseUrl)) {
            RelayLeaseManager.rejected(config)
            throw IOException("unsafe subscription destination")
        }
        val connection = RelayLeaseContract.subscription(config, relayReadTimeoutMs)
        activeRelayConnection = connection
        try {
            if (!running || FcmPush.foreground || !RelayLeaseManager.current(config)) return
            val statusCode = connection.responseCode
            if (statusCode in 300..399 || statusCode == 401 || statusCode == 403) {
                RelayLeaseManager.rejected(config)
            }
            if (statusCode !in 200..299) {
                connection.errorStream?.close()
                throw IOException("HTTP $statusCode")
            }
            if (!running || FcmPush.foreground || !RelayLeaseManager.current(config) ||
                activeRelayConnection !== connection
            ) return
            val generation = activateRelayConsumer()
            BufferedReader(InputStreamReader(connection.inputStream, Charsets.UTF_8)).use { reader ->
                readRelayStream(reader, generation, config)
            }
            if (running && consumerSource == MobileNotificationService.ConsumerSource.RELAY) {
                markRelayDisconnected()
                throw IOException("relay stream closed")
            }
        } finally {
            if (activeRelayConnection === connection) activeRelayConnection = null
            connection.disconnect()
        }
    }

    internal fun MobileNotificationService.activateRelayConsumer(): Int {
        val generation = pollGeneration.incrementAndGet()
        consumerSource = MobileNotificationService.ConsumerSource.RELAY
        relayUnavailableSince = 0L
        activePollConnection?.disconnect()
        scheduleSupplementalPoll(supplementalPollIntervalMs)
        recordRelayStatus("connected", null)
        recordRelayHeartbeat()
        runConnectedSafetyPoll()
        recordBackgroundError(notificationPermissionError())
        updateForegroundNotification("\u4e2d\u7ee7\u5df2\u8fde\u63a5")
        Log.d(tag, "relay connected; poll generation=$generation")
        return generation
    }

    internal fun MobileNotificationService.markRelayDisconnected() {
        if (relayUnavailableSince == 0L) relayUnavailableSince = System.currentTimeMillis()
        if (consumerSource == MobileNotificationService.ConsumerSource.RELAY) {
            pollGeneration.incrementAndGet()
            consumerSource = MobileNotificationService.ConsumerSource.WAITING_RELAY
        }
    }

    internal fun MobileNotificationService.activatePollingFallbackIfThresholdReached() {
        if (consumerSource == MobileNotificationService.ConsumerSource.RELAY) return
        val unavailableSince = relayUnavailableSince.takeIf { it > 0 } ?: System.currentTimeMillis()
        relayUnavailableSince = unavailableSince
        if (System.currentTimeMillis() - unavailableSince >= relayFallbackThresholdMs) {
            schedulePollingFallback("relay unavailable for ${relayFallbackThresholdMs / 60_000}m")
        }
    }

    internal fun MobileNotificationService.schedulePollingFallback(reason: String) {
        if (consumerSource == MobileNotificationService.ConsumerSource.RELAY || fallbackPollScheduled) return
        recordRelayStatus("fallback_poll", reason)
        recordBackgroundError("relay unavailable; periodic polling fallback scheduled")
        updateForegroundNotification("\u4e2d\u7ee7\u4e0d\u53ef\u7528\uff0c\u5df2\u5b89\u6392\u5468\u671f\u8865\u507f")
        scheduleSupplementalPoll(1000L)
        Log.w(tag, "scheduled periodic polling fallback: $reason")
    }

    internal fun MobileNotificationService.readRelayStream(reader: BufferedReader, generation: Int, config: MobileNotificationService.RelayConfig) {
        var eventType = ""
        val data = StringBuilder()
        while (running && consumerSource == MobileNotificationService.ConsumerSource.RELAY && pollGeneration.get() == generation) {
            val line = reader.readLine() ?: return
            if (!RelayLeaseManager.current(config)) return
            recordRelayHeartbeat()
            when {
                line.startsWith("event:") -> eventType = line.removePrefix("event:").trim()
                line.startsWith("data:") -> {
                    if (data.isNotEmpty()) data.append('\n')
                    data.append(line.removePrefix("data:").trimStart())
                }
                line.isEmpty() -> {
                    if (data.isNotEmpty() && (eventType.isEmpty() || eventType == "message")) {
                        consumeRelayEvent(data.toString(), generation)
                    }
                    eventType = ""
                    data.setLength(0)
                }
            }
        }
    }

    internal fun MobileNotificationService.consumeRelayEvent(rawData: String, generation: Int) {
        if (pollGeneration.get() != generation || consumerSource != MobileNotificationService.ConsumerSource.RELAY) return
        val signal = decodeRelayMessage(rawData) ?: return
        MobileDeliveryTrace.mark(servicePrefs(), signal, "wake_received")
        servicePrefs().edit().putLong("lastRelayDeliveredAt", System.currentTimeMillis()).apply()
        // Relay is wake-only. Even legacy payloads containing content must return to the
        // authenticated backend so message bodies never become a relay delivery path.
        triggerRelaySignalPoll(generation)
    }

    internal fun MobileNotificationService.decodeRelayMessage(rawData: String): JSONObject? {
        return runCatching {
            val outer = JSONObject(rawData)
            if (outer.optString("event").isNotBlank() && outer.optString("event") != "message") {
                return@runCatching null
            }
            when (val wrapped = outer.opt("message")) {
                is JSONObject -> wrapped
                is String -> JSONObject(wrapped)
                else -> outer
            }
        }.onFailure {
            recordRelayStatus("connected", "relay payload parse failed")
            Log.w(tag, "relay payload parse failed", it)
        }.getOrNull()
    }

    internal fun MobileNotificationService.triggerRelaySignalPoll(generation: Int) {
        synchronized(pollStateLock) {
            if (pollGeneration.get() != generation || consumerSource != MobileNotificationService.ConsumerSource.RELAY) return
            relaySignalPollPending = true
            if (pollInFlight) return
            pollInFlight = true
        }
        Thread {
            try {
                var attemptedNetwork = networkGeneration.get()
                MobilePullRecovery.run(
                    current = { running && pollGeneration.get() == generation && consumerSource == MobileNotificationService.ConsumerSource.RELAY },
                    takePending = { synchronized(pollStateLock) {
                        if (!relaySignalPollPending) {
                            false
                        } else {
                            relaySignalPollPending = false
                            true
                        }
                    } },
                    restorePending = { synchronized(pollStateLock) { relaySignalPollPending = true } },
                    poll = {
                        attemptedNetwork = networkGeneration.get()
                        pollOnce(allowRelayFallback = true, allowRelayConnected = true)
                    },
                    retryable = { backgroundPullRetryable() },
                    wait = { waitForRetry(it, attemptedNetwork) },
                )
            } finally {
                synchronized(pollStateLock) {
                    pollInFlight = false
                }
                resumePendingRelaySignalPoll()
            }
        }.apply {
            name = "companion-mobile-relay-signal-poll"
            start()
        }
    }

    internal fun MobileNotificationService.resumePendingRelaySignalPoll() {
        val generation = pollGeneration.get()
        if (relaySignalPollPending && consumerSource == MobileNotificationService.ConsumerSource.RELAY) {
            triggerRelaySignalPoll(generation)
        }
    }
