package inkline.maps

import java.awt.image.BufferedImage
import java.io.StringReader
import java.nio.file.Files
import java.nio.file.Path
import javax.imageio.ImageIO
import org.junit.jupiter.api.Assertions.assertArrayEquals
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

class MapRendererSnapshotTest {
    @Test
    fun rendersTheFixtureLikeTheGoldenImage(@TempDir tempDirectory: Path) {
        val map = javaClass.getResourceAsStream("/fixtures/snapshot.osm").use { input ->
            requireNotNull(input) { "The snapshot fixture is missing." }
            OsmXmlParser().parse(input)
        }
        val style = StyleSheetParser().parse(
            StringReader(
                """
                canvas.width=240
                canvas.height=160
                canvas.background=#f6f0e4
                water.fill=#b9dfe7
                water.stroke=#78aeb8
                road.primary.stroke=#c56c55
                road.primary.width=7
                label.size=12
                """.trimIndent(),
            ),
        )
        val actualPath = tempDirectory.resolve("snapshot.png")
        MapRenderer().render(map, style, actualPath)

        val goldenPath = Path.of("src/test/resources/golden/snapshot.png")
        if (System.getProperty("updateGolden") == "true") {
            Files.createDirectories(goldenPath.parent)
            Files.copy(actualPath, goldenPath, java.nio.file.StandardCopyOption.REPLACE_EXISTING)
            return
        }

        val expected = ImageIO.read(goldenPath.toFile())
        val actual = ImageIO.read(actualPath.toFile())
        assertImagesEqual(expected, actual)
    }

    private fun assertImagesEqual(expected: BufferedImage, actual: BufferedImage) {
        assertEquals(expected.width, actual.width)
        assertEquals(expected.height, actual.height)
        val expectedPixels = IntArray(expected.width * expected.height)
        val actualPixels = IntArray(actual.width * actual.height)
        expected.getRGB(0, 0, expected.width, expected.height, expectedPixels, 0, expected.width)
        actual.getRGB(0, 0, actual.width, actual.height, actualPixels, 0, actual.width)
        assertArrayEquals(expectedPixels, actualPixels)
    }
}