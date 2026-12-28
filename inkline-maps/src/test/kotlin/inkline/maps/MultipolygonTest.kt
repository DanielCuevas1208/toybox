package inkline.maps

import java.io.ByteArrayInputStream
import java.io.StringReader
import java.nio.charset.StandardCharsets
import java.nio.file.Files
import java.nio.file.Path
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test
import org.junit.jupiter.api.io.TempDir

class MultipolygonTest {
    @Test
    fun parsesRelationsAndStitchesOpenOuterWays() {
        val map = parseFixture()

        assertEquals(1, map.relations.size)
        assertEquals("multipolygon", map.relations.single().tags["type"])
        assertEquals(
            listOf(
                OsmRelationMember("way", 101, "outer"),
                OsmRelationMember("way", 102, "outer"),
                OsmRelationMember("way", 103, "outer"),
                OsmRelationMember("way", 201, "inner"),
            ),
            map.relations.single().members,
        )

        val assembled = MultipolygonAssembler().assemble(map).single()

        assertEquals(listOf(listOf(1L, 2L, 3L, 4L, 1L)), assembled.outerRings)
        assertEquals(listOf(listOf(5L, 6L, 7L, 8L, 5L)), assembled.innerRings)
    }

    @Test
    fun rendersAnSvgPathWithAnEvenOddHole(@TempDir tempDirectory: Path) {
        val output = tempDirectory.resolve("multipolygon.svg")
        val style = StyleSheetParser().parse(
            StringReader(
                """
                canvas.width=240
                canvas.height=160
                label.size=12
                """.trimIndent(),
            ),
        )

        MapRenderer().render(parseFixture(), style, output)

        val svg = Files.readString(output)
        assertTrue(svg.contains("""fill-rule="evenodd""""))
        assertTrue(svg.contains(">Park Lake</text>"))
        assertEquals(1, svg.lines().count { it.contains("<path") })
    }

    private fun parseFixture(): OsmMap {
        val xml = """
            <osm version="0.6">
              <node id="1" lat="34.0000" lon="-118.0000"/>
              <node id="2" lat="34.0000" lon="-117.9900"/>
              <node id="3" lat="33.9900" lon="-117.9900"/>
              <node id="4" lat="33.9900" lon="-118.0000"/>
              <node id="5" lat="33.9970" lon="-117.9970"/>
              <node id="6" lat="33.9970" lon="-117.9930"/>
              <node id="7" lat="33.9930" lon="-117.9930"/>
              <node id="8" lat="33.9930" lon="-117.9970"/>
              <way id="101"><nd ref="1"/><nd ref="2"/></way>
              <way id="102"><nd ref="3"/><nd ref="2"/></way>
              <way id="103"><nd ref="1"/><nd ref="4"/><nd ref="3"/></way>
              <way id="201"><nd ref="5"/><nd ref="6"/><nd ref="7"/><nd ref="8"/><nd ref="5"/></way>
              <relation id="301">
                <member type="way" ref="101" role="outer"/>
                <member type="way" ref="102" role="outer"/>
                <member type="way" ref="103" role="outer"/>
                <member type="way" ref="201" role="inner"/>
                <tag k="type" v="multipolygon"/>
                <tag k="natural" v="water"/>
                <tag k="name" v="Park Lake"/>
              </relation>
            </osm>
        """.trimIndent()
        return OsmXmlParser().parse(
            ByteArrayInputStream(xml.toByteArray(StandardCharsets.UTF_8)),
        )
    }
}
