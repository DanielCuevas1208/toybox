package inkline.maps

import java.io.StringReader
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Test

class StyleSheetTest {
    @Test
    fun readsCanvasAndRoadOverrides() {
        val style = StyleSheetParser().parse(
            StringReader(
                """
                canvas.width=640
                canvas.height=480
                canvas.background=#102030
                road.primary.stroke=#cc8844
                road.primary.width=9
                label.size=14
                """.trimIndent(),
            ),
        )

        assertEquals(640, style.width)
        assertEquals(480, style.height)
        assertEquals(0x10, style.background.red)
        assertEquals(0xcc, style.roadStyle("primary")?.stroke?.red)
        assertEquals(9f, style.roadStyle("primary")?.width)
        assertEquals(14, style.labelSize)
    }

    @Test
    fun rejectsMalformedColor() {
        assertThrows(IllegalArgumentException::class.java) {
            StyleSheetParser.parseColor("#12345")
        }
    }
}