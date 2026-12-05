package com.hashem.yemenbus

import android.location.Address
import android.location.Geocoder
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val GEOCODER_CHANNEL = "com.hashem.yemenbus/geocoder"
    }

    private val geocoderExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GEOCODER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "searchInBounds") {
                val query = call.argument<String>("query")?.trim().orEmpty()
                val maxResults = call.argument<Int>("maxResults") ?: 6
                val southLat = call.argument<Double>("southLat") ?: 15.20
                val westLng = call.argument<Double>("westLng") ?: 44.08
                val northLat = call.argument<Double>("northLat") ?: 15.52
                val eastLng = call.argument<Double>("eastLng") ?: 44.32

                if (query.isEmpty() || !Geocoder.isPresent()) {
                    result.success(emptyList<Map<String, Any>>())
                    return@setMethodCallHandler
                }

                geocoderExecutor.execute {
                    try {
                        val geocoder = Geocoder(applicationContext, Locale("ar"))

                        @Suppress("DEPRECATION")
                        var addresses: List<Address> = geocoder.getFromLocationName(
                            "$query، صنعاء",
                            maxResults,
                            southLat,
                            westLng,
                            northLat,
                            eastLng,
                        ) ?: emptyList()

                        if (addresses.isEmpty()) {
                            @Suppress("DEPRECATION")
                            addresses = geocoder.getFromLocationName(
                                query,
                                maxResults,
                                southLat,
                                westLng,
                                northLat,
                                eastLng,
                            ) ?: emptyList()
                        }

                        val mapped = mutableListOf<Map<String, Any>>()
                        for (addr in addresses) {
                            if (!addr.hasLatitude() || !addr.hasLongitude()) continue
                            val lat = addr.latitude
                            val lng = addr.longitude
                            if (lat !in 15.18..15.54 || lng !in 44.05..44.35) continue

                            val firstLinePart = addr.getAddressLine(0)
                                ?.split("،", ",")
                                ?.firstOrNull()
                                ?.trim()
                                ?.takeIf { it.isNotEmpty() }

                            val feature = addr.featureName?.trim()
                            val primaryName = when {
                                !feature.isNullOrEmpty() &&
                                    !feature.all { it.isDigit() || it == '+' } &&
                                    !feature.contains("+") -> feature
                                !addr.thoroughfare.isNullOrBlank() -> addr.thoroughfare.trim()
                                !addr.subLocality.isNullOrBlank() -> addr.subLocality.trim()
                                firstLinePart != null -> firstLinePart
                                else -> query
                            }

                            val secondary = listOfNotNull(
                                addr.thoroughfare?.trim(),
                                addr.subLocality?.trim(),
                                addr.locality?.trim(),
                            )
                                .distinct()
                                .filter { it.isNotEmpty() && it != primaryName }
                                .joinToString("، ")
                                .ifBlank {
                                    addr.getAddressLine(0)?.trim() ?: "صنعاء"
                                }

                            mapped.add(
                                mapOf(
                                    "name" to primaryName,
                                    "secondary" to secondary,
                                    "lat" to lat,
                                    "lng" to lng,
                                ),
                            )
                        }

                        mainHandler.post { result.success(mapped) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("GEOCODER_IO", e.message, null)
                        }
                    }
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        geocoderExecutor.shutdownNow()
        super.onDestroy()
    }
}
