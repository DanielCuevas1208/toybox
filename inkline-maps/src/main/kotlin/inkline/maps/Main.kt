package inkline.maps

import java.io.StringReader
import java.nio.file.Files
import java.nio.file.Path
import kotlin.io.path.absolute

fun main(args: Array<String>) {
    if (args.contains("--help") || args.isEmpty()) {
        printUsage()
        return
    }

    val options = CliOptions.parse(args)
    val map = Files.newInputStream(options.input).use { OsmXmlParser().parse(it) }
    val style = options.style?.let(StyleSheetParser()::parse)
        ?: StyleSheetParser().parse(StringReader(""))
    MapRenderer().render(map, style, options.output)

    println(
        "Rendered ${map.nodes.size} nodes and ${map.ways.size} ways " +
            "to ${options.output.absolute()}",
    )
}

private data class CliOptions(
    val input: Path,
    val output: Path,
    val style: Path?,
) {
    companion object {
        fun parse(args: Array<String>): CliOptions {
            val values = args.toList()
            fun option(name: String): Path? {
                val index = values.indexOf(name)
                return values.getOrNull(index + 1)?.let(Path::of)
                    ?.takeUnless { index == -1 }
            }

            val input = option("--input") ?: error("Missing --input.")
            val output = option("--output") ?: error("Missing --output.")
            val style = option("--style")
            return CliOptions(input, output, style)
        }
    }
}

private fun printUsage() {
    println(
        """
        Inkline Maps renders local OpenStreetMap XML extracts without network access.

        Usage:
          ./gradlew run --args="--input FILE --style FILE --output FILE.png"
          ./gradlew run --args="--input FILE --style FILE --output FILE.svg"

        The output extension selects PNG or SVG.
        """.trimIndent(),
    )
}