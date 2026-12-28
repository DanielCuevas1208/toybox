package inkline.maps

import java.awt.BasicStroke
import java.awt.Color
import java.awt.Font
import java.awt.Graphics2D
import java.awt.RenderingHints
import java.awt.geom.Path2D
import java.awt.image.BufferedImage
import java.nio.file.Files
import java.nio.file.Path
import java.util.Locale
import javax.imageio.ImageIO

class MapRenderer {
    fun render(map: OsmMap, style: MapStyle, output: Path) {
        Files.createDirectories(output.toAbsolutePath().parent)
        when (output.fileName.toString().substringAfterLast('.', "").lowercase()) {
            "png" -> renderPng(map, style, output)
            "svg" -> renderSvg(map, style, output)
            else -> error("Output must use the .png or .svg extension.")
        }
    }

    private fun renderPng(map: OsmMap, style: MapStyle, output: Path) {
        val image = BufferedImage(style.width, style.height, BufferedImage.TYPE_INT_ARGB)
        val graphics = image.createGraphics()
        try {
            configure(graphics)
            graphics.color = style.background
            graphics.fillRect(0, 0, style.width, style.height)

            val projection = projection(map, style)
            val multipolygons = MultipolygonAssembler().assemble(map)
            drawWaterPng(graphics, map, projection, style, multipolygons)
            drawBuildingsPng(graphics, map, projection, style, multipolygons)
            drawRoadsPng(graphics, map, projection, style)
            drawLabelsPng(graphics, map, projection, style, multipolygons)
        } finally {
            graphics.dispose()
        }

        Files.newOutputStream(output).use { stream ->
            check(ImageIO.write(image, "png", stream)) { "PNG output is not available." }
        }
    }

    private fun renderSvg(map: OsmMap, style: MapStyle, output: Path) {
        val projection = projection(map, style)
        val multipolygons = MultipolygonAssembler().assemble(map)
        val svg = buildString {
            appendLine("""<?xml version="1.0" encoding="UTF-8"?>""")
            appendLine(
                """<svg xmlns="http://www.w3.org/2000/svg" width="${style.width}" height="${style.height}" viewBox="0 0 ${style.width} ${style.height}">""",
            )
            appendLine(
                """  <rect width="100%" height="100%" fill="${cssColor(style.background)}" fill-opacity="${opacity(style.background)}"/>""",
            )
            appendWaterSvg(map, projection, style, multipolygons)
            appendBuildingsSvg(map, projection, style, multipolygons)
            appendRoadsSvg(map, projection, style)
            appendLabelsSvg(map, projection, style, multipolygons)
            appendLine("</svg>")
        }
        Files.writeString(output, svg)
    }

    private fun drawWaterPng(
        graphics: Graphics2D,
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        multipolygons.filter { isWater(it.relation) }.forEach { multipolygon ->
            drawMultipolygonPng(graphics, map, projection, multipolygon, style.waterFill, style.waterStroke, 1.5f)
        }
        val memberWayIds = multipolygonWayIds(multipolygons)
        map.ways.filter { it.id !in memberWayIds && isWater(it) }.forEach { way ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 3) {
                val path = polygonPath(points)
                graphics.color = style.waterFill
                graphics.fill(path)
                graphics.color = style.waterStroke
                graphics.stroke = BasicStroke(1.5f)
                graphics.draw(path)
            }
        }
    }

    private fun drawBuildingsPng(
        graphics: Graphics2D,
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        multipolygons.filter { isBuilding(it.relation) }.forEach { multipolygon ->
            drawMultipolygonPng(graphics, map, projection, multipolygon, style.buildingFill, style.buildingStroke, 1f)
        }
        val memberWayIds = multipolygonWayIds(multipolygons)
        map.ways.filter { it.id !in memberWayIds && isBuilding(it) }.forEach { way ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 3) {
                val path = polygonPath(points)
                graphics.color = style.buildingFill
                graphics.fill(path)
                graphics.color = style.buildingStroke
                graphics.stroke = BasicStroke(1f)
                graphics.draw(path)
            }
        }
    }

    private fun drawMultipolygonPng(
        graphics: Graphics2D,
        map: OsmMap,
        projection: WebMercatorProjection,
        multipolygon: AssembledMultipolygon,
        fill: Color,
        stroke: Color,
        strokeWidth: Float,
    ) {
        val rings = screenRings(multipolygon, map, projection)
        if (rings.isEmpty()) return
        val path = multipolygonPath(rings)
        graphics.color = fill
        graphics.fill(path)
        graphics.color = stroke
        graphics.stroke = BasicStroke(strokeWidth)
        graphics.draw(path)
    }

    private fun drawRoadsPng(
        graphics: Graphics2D,
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
    ) {
        map.ways.mapNotNull { way ->
            val highway = way.tags["highway"] ?: return@mapNotNull null
            val roadStyle = style.roadStyle(highway) ?: return@mapNotNull null
            way to roadStyle
        }.sortedByDescending { (_, roadStyle) -> roadStyle.width }.forEach { (way, roadStyle) ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 2) {
                graphics.color = roadStyle.stroke
                graphics.stroke = BasicStroke(
                    roadStyle.width,
                    BasicStroke.CAP_ROUND,
                    BasicStroke.JOIN_ROUND,
                )
                graphics.draw(polylinePath(points))
            }
        }
    }

    private fun drawLabelsPng(
        graphics: Graphics2D,
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        graphics.color = style.labelColor
        graphics.font = Font(style.labelFont, Font.PLAIN, style.labelSize)
        labels(map, projection, multipolygons).forEach { label ->
            val metrics = graphics.fontMetrics
            graphics.drawString(label.text, (label.position.x - metrics.stringWidth(label.text) / 2).toFloat(), label.position.y.toFloat())
        }
    }

    private fun StringBuilder.appendWaterSvg(
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        multipolygons.filter { isWater(it.relation) }.forEach { multipolygon ->
            appendMultipolygonSvg(
                map,
                projection,
                multipolygon,
                cssColor(style.waterFill),
                opacity(style.waterFill),
                cssColor(style.waterStroke),
                opacity(style.waterStroke),
                1.5,
            )
        }
        val memberWayIds = multipolygonWayIds(multipolygons)
        map.ways.filter { it.id !in memberWayIds && isWater(it) }.forEach { way ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 3) {
                appendLine(
                    """  <polygon points="${pointList(points)}" fill="${cssColor(style.waterFill)}" fill-opacity="${opacity(style.waterFill)}" stroke="${cssColor(style.waterStroke)}" stroke-opacity="${opacity(style.waterStroke)}" stroke-width="1.5"/>""",
                )
            }
        }
    }

    private fun StringBuilder.appendBuildingsSvg(
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        multipolygons.filter { isBuilding(it.relation) }.forEach { multipolygon ->
            appendMultipolygonSvg(
                map,
                projection,
                multipolygon,
                cssColor(style.buildingFill),
                opacity(style.buildingFill),
                cssColor(style.buildingStroke),
                opacity(style.buildingStroke),
                1.0,
            )
        }
        val memberWayIds = multipolygonWayIds(multipolygons)
        map.ways.filter { it.id !in memberWayIds && isBuilding(it) }.forEach { way ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 3) {
                appendLine(
                    """  <polygon points="${pointList(points)}" fill="${cssColor(style.buildingFill)}" fill-opacity="${opacity(style.buildingFill)}" stroke="${cssColor(style.buildingStroke)}" stroke-opacity="${opacity(style.buildingStroke)}" stroke-width="1"/>""",
                )
            }
        }
    }

    private fun StringBuilder.appendMultipolygonSvg(
        map: OsmMap,
        projection: WebMercatorProjection,
        multipolygon: AssembledMultipolygon,
        fill: String,
        fillOpacity: String,
        stroke: String,
        strokeOpacity: String,
        strokeWidth: Double,
    ) {
        val rings = screenRings(multipolygon, map, projection)
        if (rings.isEmpty()) return
        appendLine(
            """  <path d="${pathData(rings)}" fill="$fill" fill-opacity="$fillOpacity" fill-rule="evenodd" stroke="$stroke" stroke-opacity="$strokeOpacity" stroke-width="${number(strokeWidth)}"/>""",
        )
    }

    private fun StringBuilder.appendRoadsSvg(
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
    ) {
        map.ways.mapNotNull { way ->
            val highway = way.tags["highway"] ?: return@mapNotNull null
            val roadStyle = style.roadStyle(highway) ?: return@mapNotNull null
            way to roadStyle
        }.sortedByDescending { (_, roadStyle) -> roadStyle.width }.forEach { (way, roadStyle) ->
            val points = pointsFor(way, map, projection)
            if (points.size >= 2) {
                appendLine(
                    """  <polyline points="${pointList(points)}" fill="none" stroke="${cssColor(roadStyle.stroke)}" stroke-opacity="${opacity(roadStyle.stroke)}" stroke-width="${number(roadStyle.width.toDouble())}" stroke-linecap="round" stroke-linejoin="round"/>""",
                )
            }
        }
    }

    private fun StringBuilder.appendLabelsSvg(
        map: OsmMap,
        projection: WebMercatorProjection,
        style: MapStyle,
        multipolygons: List<AssembledMultipolygon>,
    ) {
        val font = xmlEscape(style.labelFont)
        labels(map, projection, multipolygons).forEach { label ->
            appendLine(
                """  <text x="${number(label.position.x)}" y="${number(label.position.y)}" text-anchor="middle" font-family="$font" font-size="${style.labelSize}" fill="${cssColor(style.labelColor)}" fill-opacity="${opacity(style.labelColor)}">${xmlEscape(label.text)}</text>""",
            )
        }
    }

    private fun projection(map: OsmMap, style: MapStyle): WebMercatorProjection =
        WebMercatorProjection(map.bounds(), style.width, style.height)

    private fun pointsFor(
        way: OsmWay,
        map: OsmMap,
        projection: WebMercatorProjection,
    ): List<ScreenPoint> =
        pointsFor(way.nodeReferences, map, projection)

    private fun pointsFor(
        nodeReferences: List<Long>,
        map: OsmMap,
        projection: WebMercatorProjection,
    ): List<ScreenPoint> =
        nodeReferences.mapNotNull { map.nodes[it]?.let { node -> projection.project(node.coordinate) } }

    private fun screenRings(
        multipolygon: AssembledMultipolygon,
        map: OsmMap,
        projection: WebMercatorProjection,
    ): List<List<ScreenPoint>> {
        val outerRings = multipolygon.outerRings
            .map { pointsFor(it, map, projection) }
            .filter { it.size >= 3 }
        if (outerRings.isEmpty()) return emptyList()
        val innerRings = multipolygon.innerRings
            .map { pointsFor(it, map, projection) }
            .filter { it.size >= 3 }
        return outerRings + innerRings
    }

    private fun polygonPath(points: List<ScreenPoint>): Path2D.Double =
        Path2D.Double().also { path ->
            path.moveTo(points.first().x, points.first().y)
            points.drop(1).forEach { point -> path.lineTo(point.x, point.y) }
            path.closePath()
        }

    private fun multipolygonPath(rings: List<List<ScreenPoint>>): Path2D.Double =
        Path2D.Double(Path2D.WIND_EVEN_ODD).also { path ->
            rings.forEach { points ->
                path.moveTo(points.first().x, points.first().y)
                points.drop(1).forEach { point -> path.lineTo(point.x, point.y) }
                path.closePath()
            }
        }

    private fun polylinePath(points: List<ScreenPoint>): Path2D.Double =
        Path2D.Double().also { path ->
            path.moveTo(points.first().x, points.first().y)
            points.drop(1).forEach { point -> path.lineTo(point.x, point.y) }
        }

    private fun labels(
        map: OsmMap,
        projection: WebMercatorProjection,
        multipolygons: List<AssembledMultipolygon>,
    ): List<Label> {
        val relationLabels = multipolygons.mapNotNull { multipolygon ->
            val name = multipolygon.relation.tags["name"] ?: return@mapNotNull null
            val points = multipolygon.outerRings.firstOrNull()
                ?.let { pointsFor(it, map, projection) }
                .orEmpty()
            if (points.isEmpty()) null else Label(name, midpoint(points))
        }
        val memberWayIds = multipolygonWayIds(multipolygons)
        val wayLabels = map.ways.filter { it.id !in memberWayIds }.mapNotNull { way ->
            val name = way.tags["name"] ?: return@mapNotNull null
            val points = pointsFor(way, map, projection)
            if (points.isEmpty()) null else Label(name, midpoint(points))
        }
        val nodeLabels = map.nodes.values.mapNotNull { node ->
            val name = node.tags["name"] ?: return@mapNotNull null
            Label(name, projection.project(node.coordinate))
        }
        return (relationLabels + wayLabels + nodeLabels).distinctBy(Label::text)
    }

    private fun midpoint(points: List<ScreenPoint>): ScreenPoint {
        val totalX = points.sumOf(ScreenPoint::x)
        val totalY = points.sumOf(ScreenPoint::y)
        return ScreenPoint(totalX / points.size, totalY / points.size)
    }

    private fun configure(graphics: Graphics2D) {
        graphics.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON)
        graphics.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY)
        graphics.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE)
    }

    private fun isWater(way: OsmWay): Boolean =
        way.tags["natural"] == "water" ||
            way.tags["waterway"] == "riverbank" ||
            way.tags["landuse"] == "basin"

    private fun isWater(relation: OsmRelation): Boolean =
        relation.tags["natural"] == "water" ||
            relation.tags["waterway"] == "riverbank" ||
            relation.tags["landuse"] == "basin"

    private fun isBuilding(way: OsmWay): Boolean =
        way.tags.containsKey("building")

    private fun isBuilding(relation: OsmRelation): Boolean =
        relation.tags.containsKey("building")

    private fun multipolygonWayIds(multipolygons: List<AssembledMultipolygon>): Set<Long> =
        multipolygons.flatMap(AssembledMultipolygon::memberWayIds).toSet()

    private fun pointList(points: List<ScreenPoint>): String =
        points.joinToString(" ") { "${number(it.x)},${number(it.y)}" }

    private fun cssColor(color: Color): String =
        "#%02x%02x%02x".format(Locale.US, color.red, color.green, color.blue)

    private fun opacity(color: Color): String =
        number(color.alpha / 255.0)

    private fun number(value: Double): String =
        String.format(Locale.US, "%.3f", value).trimEnd('0').trimEnd('.')

    private fun pathData(rings: List<List<ScreenPoint>>): String =
        rings.joinToString(" ") { points ->
            "M ${number(points.first().x)} ${number(points.first().y)} " +
                points.drop(1).joinToString(" ") { point -> "L ${number(point.x)} ${number(point.y)}" } +
                " Z"
        }

    private fun xmlEscape(value: String): String =
        value
            .replace("&", "&amp;")
            .replace("\"", "&quot;")
            .replace("<", "&lt;")
            .replace(">", "&gt;")
            .replace("'", "&apos;")

    private data class Label(
        val text: String,
        val position: ScreenPoint,
    )
}
