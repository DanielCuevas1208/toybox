package inkline.maps

import java.io.InputStream
import javax.xml.stream.XMLInputFactory
import javax.xml.stream.XMLStreamConstants
import javax.xml.stream.XMLStreamReader

class OsmXmlParser {
    fun parse(input: InputStream): OsmMap {
        val nodes = linkedMapOf<Long, OsmNode>()
        val ways = mutableListOf<OsmWay>()
        val relations = mutableListOf<OsmRelation>()
        val factory = XMLInputFactory.newFactory()
        setSafeXmlProperties(factory)

        val reader = factory.createXMLStreamReader(input)
        var nodeBuilder: NodeBuilder? = null
        var wayBuilder: WayBuilder? = null
        var relationBuilder: RelationBuilder? = null

        try {
            while (reader.hasNext()) {
                when (reader.next()) {
                    XMLStreamConstants.START_ELEMENT -> when (reader.localName) {
                        "node" -> nodeBuilder = NodeBuilder(
                            id = reader.requiredLong("id"),
                            latitude = reader.requiredDouble("lat"),
                            longitude = reader.requiredDouble("lon"),
                        )

                        "way" -> wayBuilder = WayBuilder(reader.requiredLong("id"))

                        "relation" -> relationBuilder = RelationBuilder(reader.requiredLong("id"))

                        "nd" -> wayBuilder?.references?.add(reader.requiredLong("ref"))

                        "member" -> relationBuilder?.members?.add(
                            OsmRelationMember(
                                type = reader.requiredAttribute("type"),
                                reference = reader.requiredLong("ref"),
                                role = reader.getAttributeValue(null, "role").orEmpty(),
                            ),
                        )

                        "tag" -> {
                            val key = reader.requiredAttribute("k")
                            val value = reader.requiredAttribute("v")
                            when {
                                nodeBuilder != null -> nodeBuilder?.tags?.set(key, value)
                                wayBuilder != null -> wayBuilder?.tags?.set(key, value)
                                relationBuilder != null -> relationBuilder?.tags?.set(key, value)
                            }
                        }
                    }

                    XMLStreamConstants.END_ELEMENT -> when (reader.localName) {
                        "node" -> nodeBuilder?.let { builder ->
                            nodes[builder.id] = OsmNode(
                                id = builder.id,
                                coordinate = Coordinate(builder.latitude, builder.longitude),
                                tags = builder.tags.toMap(),
                            )
                            nodeBuilder = null
                        }

                        "way" -> wayBuilder?.let { builder ->
                            ways += OsmWay(
                                id = builder.id,
                                nodeReferences = builder.references.toList(),
                                tags = builder.tags.toMap(),
                            )
                            wayBuilder = null
                        }

                        "relation" -> relationBuilder?.let { builder ->
                            relations += OsmRelation(
                                id = builder.id,
                                members = builder.members.toList(),
                                tags = builder.tags.toMap(),
                            )
                            relationBuilder = null
                        }
                    }
                }
            }
        } finally {
            reader.close()
        }

        return OsmMap(nodes = nodes, ways = ways, relations = relations)
    }

    private fun setSafeXmlProperties(factory: XMLInputFactory) {
        runCatching {
            factory.setProperty(XMLInputFactory.SUPPORT_DTD, false)
        }
        runCatching {
            factory.setProperty("javax.xml.stream.isSupportingExternalEntities", false)
        }
    }

    private class NodeBuilder(
        val id: Long,
        val latitude: Double,
        val longitude: Double,
        val tags: MutableMap<String, String> = linkedMapOf(),
    )

    private class WayBuilder(
        val id: Long,
        val references: MutableList<Long> = mutableListOf(),
        val tags: MutableMap<String, String> = linkedMapOf(),
    )

    private class RelationBuilder(
        val id: Long,
        val members: MutableList<OsmRelationMember> = mutableListOf(),
        val tags: MutableMap<String, String> = linkedMapOf(),
    )

    private fun XMLStreamReader.requiredAttribute(name: String): String =
        getAttributeValue(null, name) ?: error("Missing '$name' on <$localName>.")

    private fun XMLStreamReader.requiredLong(name: String): Long =
        requiredAttribute(name).toLongOrNull() ?: error("Attribute '$name' must be a whole number.")

    private fun XMLStreamReader.requiredDouble(name: String): Double =
        requiredAttribute(name).toDoubleOrNull() ?: error("Attribute '$name' must be a number.")
}
