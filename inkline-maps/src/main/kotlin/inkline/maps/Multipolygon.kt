package inkline.maps

data class AssembledMultipolygon(
    val relation: OsmRelation,
    val outerRings: List<List<Long>>,
    val innerRings: List<List<Long>>,
) {
    val memberWayIds: Set<Long>
        get() = relation.members
            .filter { it.type == "way" && it.role in setOf("outer", "inner") }
            .map(OsmRelationMember::reference)
            .toSet()
}

class MultipolygonAssembler {
    fun assemble(map: OsmMap): List<AssembledMultipolygon> {
        val waysById = map.ways.associateBy(OsmWay::id)
        return map.relations
            .asSequence()
            .filter { it.tags["type"] == "multipolygon" }
            .mapNotNull { relation -> assemble(relation, waysById) }
            .toList()
    }

    private fun assemble(
        relation: OsmRelation,
        waysById: Map<Long, OsmWay>,
    ): AssembledMultipolygon? {
        val waysByRole = relation.members
            .asSequence()
            .filter { it.type == "way" && it.role in setOf("outer", "inner") }
            .mapNotNull { member -> waysById[member.reference]?.let { member.role to it } }
            .groupBy({ it.first }, { it.second })

        val outerRings = stitchRings(waysByRole["outer"].orEmpty())
        if (outerRings.isEmpty()) return null

        return AssembledMultipolygon(
            relation = relation,
            outerRings = outerRings,
            innerRings = stitchRings(waysByRole["inner"].orEmpty()),
        )
    }

    private fun stitchRings(ways: List<OsmWay>): List<List<Long>> {
        val pending = ways
            .filter { it.nodeReferences.size >= 2 }
            .toMutableList()
        val rings = mutableListOf<List<Long>>()

        while (pending.isNotEmpty()) {
            val ring = pending.removeAt(0).nodeReferences.toMutableList()
            while (ring.first() != ring.last()) {
                val appendedIndex = pending.indexOfFirst { way ->
                    way.nodeReferences.firstOrNull() == ring.last() ||
                        way.nodeReferences.lastOrNull() == ring.last()
                }
                if (appendedIndex >= 0) {
                    val next = pending.removeAt(appendedIndex).nodeReferences
                    val oriented = if (next.first() == ring.last()) next else next.asReversed()
                    ring.addAll(oriented.drop(1))
                    continue
                }

                val prependedIndex = pending.indexOfFirst { way ->
                    way.nodeReferences.firstOrNull() == ring.first() ||
                        way.nodeReferences.lastOrNull() == ring.first()
                }
                if (prependedIndex < 0) break

                val next = pending.removeAt(prependedIndex).nodeReferences
                val oriented = if (next.last() == ring.first()) next else next.asReversed()
                ring.addAll(0, oriented.dropLast(1))
            }

            if (ring.first() == ring.last() && ring.size >= 4) {
                rings += ring.toList()
            }
        }

        return rings
    }
}
