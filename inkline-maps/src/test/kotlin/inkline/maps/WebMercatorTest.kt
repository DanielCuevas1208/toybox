package inkline.maps

import kotlin.math.abs
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class WebMercatorTest {
    @Test
    fun projectsTheEquatorAndPrimeMeridianToTheCenter() {
        val projection = WebMercatorProjection(
            bounds = GeoBounds(-1.0, -1.0, 1.0, 1.0),
            width = 1000,
            height = 500,
            padding = 0.0,
        )

        val center = projection.project(Coordinate(0.0, 0.0))

        assertEquals(500.0, center.x, 0.000001)
        assertEquals(250.0, center.y, 0.000001)
    }

    @Test
    fun keepsHighLatitudesFinite() {
        val projected = WebMercatorProjection.normalizedY(85.0)

        assertTrue(projected in 0.0..1.0)
        assertTrue(abs(projected - 0.0016) < 0.001)
    }
}