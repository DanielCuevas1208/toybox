package inkline.maps

import kotlin.math.max
import kotlin.math.min

data class Coordinate(
    val latitude: Double,
    val longitude: Double,
)

data class OsmNode(
    val id: Long,
    val coordinate: Coordinate,
    val tags: Map<String, String> = emptyMap(),
)

data class OsmWay(
    val id: Long,
    val nodeReferences: List<Long>,
    val tags: Map<String, String> = emptyMap(),
)

data class OsmRelationMember(
    val type: String,
    val reference: Long,
    val role: String,
)

data class OsmRelation(
    val id: Long,
    val members: List<OsmRelationMember>,
    val tags: Map<String, String> = emptyMap(),
)

data class OsmMap(
    val nodes: Map<Long, OsmNode>,
    val ways: List<OsmWay>,
    val relations: List<OsmRelation> = emptyList(),
)

data class GeoBounds(
    val minLatitude: Double,
    val minLongitude: Double,
    val maxLatitude: Double,
    val maxLongitude: Double,
) {
    init {
        require(minLatitude <= maxLatitude) { "Minimum latitude must not exceed maximum latitude." }
        require(minLongitude <= maxLongitude) { "Minimum longitude must not exceed maximum longitude." }
    }

    fun padded(): GeoBounds {
        val latitudePadding = max((maxLatitude - minLatitude) * 0.04, 0.001)
        val longitudePadding = max((maxLongitude - minLongitude) * 0.04, 0.001)
        return GeoBounds(
            minLatitude = max(minLatitude - latitudePadding, -85.0),
            minLongitude = minLongitude - longitudePadding,
            maxLatitude = min(maxLatitude + latitudePadding, 85.0),
            maxLongitude = maxLongitude + longitudePadding,
        )
    }
}

fun OsmMap.bounds(): GeoBounds {
    require(nodes.isNotEmpty()) { "The OSM extract does not contain nodes." }
    val coordinates = nodes.values.map(OsmNode::coordinate)
    return GeoBounds(
        minLatitude = coordinates.minOf(Coordinate::latitude),
        minLongitude = coordinates.minOf(Coordinate::longitude),
        maxLatitude = coordinates.maxOf(Coordinate::latitude),
        maxLongitude = coordinates.maxOf(Coordinate::longitude),
    ).padded()
}
