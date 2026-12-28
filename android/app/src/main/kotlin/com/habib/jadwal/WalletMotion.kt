package com.habib.jadwal

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

// Only subscribed while a card is in front. Android fuses gyro and gravity
// without requiring a compass. No sensor data is persisted.
@Suppress("DEPRECATION")
internal class WalletMotion(private val activity: Activity, messenger: BinaryMessenger) :
    EventChannel.StreamHandler, SensorEventListener {
    private val channel = EventChannel(messenger, "esok/wallet-motion")
    private val manager = activity.getSystemService(SensorManager::class.java)
    private val sensor = manager?.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
        ?: manager?.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
    private val base = FloatArray(9)
    private val matrix = FloatArray(9)
    private val delta = FloatArray(3)
    private var sink: EventChannel.EventSink? = null
    private var rotation = -1
    private var x = 0.0
    private var y = 0.0
    private var lastX = 0.0
    private var lastY = 0.0
    private var previousRate: Float? = null
    private var resumed = false

    init { channel.setStreamHandler(this) }

    override fun onListen(args: Any?, events: EventChannel.EventSink) {
        sink = events
        if (resumed) start()
    }

    override fun onCancel(args: Any?) {
        sink = null
        stop()
    }

    fun resume() {
        resumed = true
        if (sink != null) start()
    }

    fun pause() {
        resumed = false
        stop()
    }

    fun dispose() {
        onCancel(null)
        channel.setStreamHandler(null)
    }

    private fun start() {
        if (previousRate != null) return
        val display = activity.windowManager.defaultDisplay
        val current = display.mode
        val rate = display.supportedModes.filter {
            it.physicalWidth == current.physicalWidth && it.physicalHeight == current.physicalHeight
        }.maxOfOrNull { it.refreshRate } ?: current.refreshRate
        val params = activity.window.attributes
        previousRate = params.preferredRefreshRate
        if (rate > current.refreshRate) {
            params.preferredRefreshRate = rate
            activity.window.attributes = params
        }
        if (sensor != null) manager?.registerListener(this, sensor, if (rate > 90) 8333 else 16667)
    }

    private fun stop() {
        manager?.unregisterListener(this)
        rotation = -1
        previousRate?.let { rate ->
            val params = activity.window.attributes
            if (params.preferredRefreshRate != rate) {
                params.preferredRefreshRate = rate
                activity.window.attributes = params
            }
        }
        previousRate = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        val out = sink ?: return
        if (!resumed) return
        SensorManager.getRotationMatrixFromVector(matrix, event.values)
        val orientation = activity.windowManager.defaultDisplay.rotation
        if (orientation != rotation) {
            rotation = orientation
            matrix.copyInto(base)
            x = 0.0
            y = 0.0
        }
        SensorManager.getAngleChange(delta, matrix, base)
        val a = delta[2].toDouble()
        val b = delta[1].toDouble()
        val dx = when (rotation) {
            Surface.ROTATION_90 -> -b
            Surface.ROTATION_180 -> -a
            Surface.ROTATION_270 -> b
            else -> a
        }
        val dy = when (rotation) {
            Surface.ROTATION_90 -> a
            Surface.ROTATION_180 -> -b
            Surface.ROTATION_270 -> -a
            else -> b
        }
        x += .22 * ((dx * .48).coerceIn(-.22, .22) - x)
        y += .22 * ((dy * .48).coerceIn(-.18, .18) - y)
        if (abs(x - lastX) + abs(y - lastY) < .0025) return
        lastX = x
        lastY = y
        out.success(listOf(x, y))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
}
