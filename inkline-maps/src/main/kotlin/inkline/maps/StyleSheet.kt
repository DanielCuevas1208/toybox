package inkline.maps

import java.awt.Color
import java.io.Reader
import java.nio.file.Files
import java.nio.file.Path

data class RoadStyle(
    val stroke: Color,
    val width: Float,
)

data class MapStyle(
    val width: Int,
    val height: Int,
    val background: Color,
    val waterFill: Color,
    val waterStroke: Color,
    val buildingFill: Color,
    val buildingStroke: Color,
    val roads: Map<String, RoadStyle>,
    val labelColor: Color,
    val labelFont: String,
    val labelSize: Int,
) {
    fun roadStyle(highway: String): RoadStyle? =
        roads[highway] ?: roads["residential"]
}

class StyleSheetParser {
    fun parse(reader: Reader): MapStyle {
        val values = linkedMapOf<String, String>()
        reader.buffered().forEachLine { rawLine ->
            val line = rawLine.trim()
            if (line.isEmpty() || line.startsWith("#")) return@forEachLine
            val separator = line.indexOf('=')
            require(separator > 0) { "Style lines need the form key=value: $line" }
            val key = line.substring(0, separator).trim()
            val value = line.substring(separator + 1).trim()
            values[key] = value
        }

        fun value(key: String, fallback: String): String = values[key] ?: fallback
        fun color(key: String, fallback: String): Color = parseColor(value(key, fallback))
        fun integer(key: String, fallback: Int): Int =
            value(key, fallback.toString()).toIntOrNull()?.also {
                require(it > 0) { "$key must be greater than zero." }
            } ?: error("$key must be a whole number.")
        fun width(key: String, fallback: Float): Float =
            value(key, fallback.toString()).toFloatOrNull()?.also {
                require(it > 0f) { "$key must be greater than zero." }
            } ?: error("$key must be a number.")

        val roads = linkedMapOf<String, RoadStyle>()
        roadDefaults.forEach { (highway, defaultStyle) ->
            roads[highway] = RoadStyle(
                stroke = color("road.$highway.stroke", defaultStyle.first),
                width = width("road.$highway.width", defaultStyle.second),
            )
        }

        return MapStyle(
            width = integer("canvas.width", 1200),
            height = integer("canvas.height", 800),
            background = color("canvas.background", "#f6f0e4"),
            waterFill = color("water.fill", "#b8dce5"),
            waterStroke = color("water.stroke", "#79aebb"),
            buildingFill = color("building.fill", "#e5d5bf"),
            buildingStroke = color("building.stroke", "#b99d7d"),
            roads = roads,
            labelColor = color("label.fill", "#413a35"),
            labelFont = value("label.font", "SansSerif"),
            labelSize = integer("label.size", 18),
        )
    }

    fun parse(path: Path): MapStyle =
        Files.newBufferedReader(path).use(::parse)

    companion object {
        private val roadDefaults = linkedMapOf(
            "motorway" to ("#c76e58" to 8f),
            "primary" to ("#d18b62" to 6f),
            "secondary" to ("#e1ad72" to 5f),
            "tertiary" to ("#edc98f" to 4f),
            "residential" to ("#fffaf1" to 3f),
            "service" to ("#fffaf1" to 2f),
            "unclassified" to ("#fffaf1" to 3f),
            "living_street" to ("#fffaf1" to 3f),
        )

        fun parseColor(value: String): Color {
            val hex = value.removePrefix("#")
            require(hex.length == 6 || hex.length == 8) {
                "Colors must use #RRGGBB or #AARRGGBB: $value"
            }
            val number = hex.toLongOrNull(16) ?: error("Invalid color: $value")
            return if (hex.length == 6) {
                Color(number.toInt())
            } else {
                Color(
                    (number shr 16).toInt() and 0xff,
                    (number shr 8).toInt() and 0xff,
                    number.toInt() and 0xff,
                    (number shr 24).toInt() and 0xff,
                )
            }
        }
    }
}