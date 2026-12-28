package inkline.maps

import java.io.ByteArrayInputStream
import java.nio.charset.StandardCharsets
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

class OsmXmlParserTest {
    @Test
    fun parsesNodesWaysAndTags() {
        val xml = """
            <osm version="0.6">
              <node id="10" lat="51.5" lon="-0.1"><tag k="name" v="Station"/></node>
              <node id="11" lat="51.6" lon="-0.2"/>
              <way id="20"><nd ref="10"/><nd ref="11"/><tag k="highway" v="primary"/></way>
            </osm>
        """.trimIndent()

        val map = OsmXmlParser().parse(ByteArrayInputStream(xml.toByteArray(StandardCharsets.UTF_8)))

        assertEquals(2, map.nodes.size)
        assertEquals(Coordinate(51.5, -0.1), map.nodes.getValue(10).coordinate)
        assertEquals("Station", map.nodes.getValue(10).tags["name"])
        assertEquals(listOf(10L, 11L), map.ways.single().nodeReferences)
        assertEquals("primary", map.ways.single().tags["highway"])
        assertTrue(map.ways.single().id == 20L)
    }
}