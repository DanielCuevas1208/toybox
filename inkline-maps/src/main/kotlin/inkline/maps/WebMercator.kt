package inkline.maps

import kotlin.math.PI
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.tan

data class ScreenPoint(
    val x: Double,
    val y: Double,
)

class WebMercatorProjection(
    bounds: GeoBounds,
    private val width: Int,
    private val height: Int,
    private val padding: Double = 24.0,
) {
    private val minX = normalizedX(bounds.minLongitude)
    private val maxX = normalizedX(bounds.maxLongitude)
    private val minY = normalizedY(bounds.maxLatitude)
    private val maxY = normalizedY(bounds.minLatitude)

    init {
        require(width > 2 * padding) { "Canvas width must exceed horizontal padding." }
        require(height > 2 * padding) { "Canvas height must exceed vertical padding." }
        require(maxX > minX) { "The extract needs at least two longitude values." }
        require(maxY > minY) { "The extract needs at least two latitude values." }
    }

    fun project(coordinate: Coordinate): ScreenPoint {
        val xFraction = ((normalizedX(coordinate.longitude) - minX) / (maxX - minX)).coerceIn(0.0, 1.0)
        val yFraction = ((normalizedY(coordinate.latitude) - minY) / (maxY - minY)).coerceIn(0.0, 1.0)
        return ScreenPoint(
            x = padding + xFraction * (width - 2 * padding),
            y = padding + yFraction * (height - 2 * padding),
        )
    }

    companion object {
        private const val MAX_LATITUDE = 85.05112878

        fun normalizedX(longitude: Double): Double =
            (longitude + 180.0) / 360.0

        fun normalizedY(latitude: Double): Double {
            val safeLatitude = latitude.coerceIn(-MAX_LATITUDE, MAX_LATITUDE)
            val radians = Math.toRadians(safeLatitude)
            return (1.0 - ln(tan(PI / 4.0 + radians / 2.0)) / PI) / 2.0
        }
    }
}