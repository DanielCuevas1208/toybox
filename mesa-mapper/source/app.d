module app;

import std.conv : ConvException, to;
import std.file : write;
import std.format : format;
import std.getopt;
import std.math : sqrt;
import std.random : Mt19937, uniform;
import std.stdio;
import std.string : split, strip;
import mesamapper;

/// Parse "x,y" text into a point.
Point parseQueryPoint(string text)
{
    auto parts = text.split(",");
    if (parts.length != 2)
        throw new Exception("Query must look like X,Y");
    return Point(parts[0].strip.to!double, parts[1].strip.to!double);
}

/// A fixed, reproducible point set for the built-in demo.
Point[] samplePoints()
{
    auto rng = Mt19937(20240701);
    Point[] pts;
    foreach (i; 0 .. 64)
    {
        double x = uniform(1.0, 99.0, rng);
        double y = uniform(1.0, 75.0, rng);
        pts ~= Point(x, y);
    }
    return pts;
}

int main(string[] args)
{
    string output;
    string sizeText;
    bool noSites;
    bool noHull;
    bool noDelaunay;
    bool noVoronoi;
    string queryText;
    bool showStats;
    bool showHelpFlag;

    auto getoptResult = getopt(args,
        "output|o", &output,
        "size|s", &sizeText,
        "no-sites", &noSites,
        "no-hull", &noHull,
        "no-delaunay", &noDelaunay,
        "no-voronoi", &noVoronoi,
        "query|q", &queryText,
        "stats", &showStats,
        "help|h", &showHelpFlag);

    if (showHelpFlag)
    {
        printHelp();
        return 0;
    }

    SvgOptions opts;
    opts.drawSites = !noSites;
    opts.drawHull = !noHull;
    opts.drawDelaunay = !noDelaunay;
    opts.drawVoronoi = !noVoronoi;

    if (sizeText.length > 0)
    {
        auto parts = sizeText.split("x");
        if (parts.length != 2)
        {
            stderr.writeln("Invalid size. Use WIDTHxHEIGHT, for example 900x700.");
            return 2;
        }
        try
        {
            opts.width = parts[0].strip.to!double;
            opts.height = parts[1].strip.to!double;
        }
        catch (ConvException)
        {
            stderr.writeln("Invalid size. Use WIDTHxHEIGHT, for example 900x700.");
            return 2;
        }
    }

    Point[] pts;
    string sourceName;
    if (args.length >= 2)
    {
        sourceName = args[1];
        try
        {
            pts = readPointsFile(sourceName);
        }
        catch (Exception e)
        {
            stderr.writeln("Cannot read the point file: ", e.msg);
            return 2;
        }
    }
    else
    {
        pts = samplePoints();
        sourceName = "built-in sample";
    }

    if (pts.length == 0)
    {
        stderr.writeln("The point file contains no valid points.");
        return 2;
    }

    Point[] deduped = dedupePoints(pts);
    if (deduped.length < 3)
    {
        stderr.writeln("Need at least three distinct points.");
        return 2;
    }

    Triangulation tri = triangulate(deduped);
    Point[] hull = convexHull(deduped);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);

    if (output.length == 0)
        output = "mesa-mapper.svg";
    string svg = renderSvg(tri.points, hull, tri.triangles, vd, opts);
    write(output, svg);

    writeln("Source:      ", sourceName);
    writeln("Points:      ", deduped.length);
    writeln("Triangles:   ", tri.triangles.length);
    writeln("Hull:        ", hull.length);
    writeln("Voronoi:     ", vd.cells.length);
    writeln("SVG written: ", output);

    if (showStats)
    {
        double total = diagramArea(vd);
        int best = indexOfLargestCell(vd);
        writeln(format("Cells:       %d", vd.cells.length));
        writeln(format("Covered area: %.2f", total));
        if (best >= 0)
        {
            VoronoiCell cell = vd.cells[best];
            writeln(format("Largest cell: %.2f at site (%.2f, %.2f)",
                           cellArea(cell),
                           tri.points[cell.site].x, tri.points[cell.site].y));
        }
    }

    if (queryText.length > 0)
    {
        Point q;
        try
        {
            q = parseQueryPoint(queryText);
        }
        catch (Exception e)
        {
            stderr.writeln("Invalid query: ", e.msg);
            return 2;
        }
        Point[][] cells;
        foreach (c; vd.cells)
            cells ~= c.polygon;
        GridIndex idx;
        idx.build(cells);
        int hit = idx.containingIndex(q, cells);
        if (hit < 0)
        {
            int nearest = idx.nearestIndex(q, cells);
            if (nearest < 0)
                writeln("Query (", q.x, ", ", q.y, "): no cell contains this point.");
            else
            {
                double dist = sqrt(pointToPolygonDistanceSquared(q, vd.cells[nearest].polygon));
                writeln("Query (", q.x, ", ", q.y, "): no cell contains this point. ",
                        "The nearest cell is site ", vd.cells[nearest].site, " (",
                        tri.points[vd.cells[nearest].site].x, ", ",
                        tri.points[vd.cells[nearest].site].y, ") at distance ",
                        format("%.2f", dist), ".");
            }
        }
        else
            writeln("Query (", q.x, ", ", q.y, "): inside the Voronoi cell of site ",
                    vd.cells[hit].site, " (", tri.points[vd.cells[hit].site].x, ", ",
                    tri.points[vd.cells[hit].site].y, ").");
    }

    return 0;
}

void printHelp()
{
    writeln("mesa-mapper - draw convex hulls and Delaunay triangulations");
    writeln();
    writeln("Usage:");
    writeln("  mesa-mapper [options] [points-file]");
    writeln();
    writeln("With no points file, a built-in sample set is used.");
    writeln();
    writeln("Options:");
    writeln("  -o, --output FILE     SVG output file (default: mesa-mapper.svg)");
    writeln("  -s, --size WIDTHxH    image size in pixels (default: 900x700)");
    writeln("      --no-sites        do not draw the input points");
    writeln("      --no-hull         do not draw the convex hull");
    writeln("      --no-delaunay     do not draw the triangulation");
    writeln("      --no-voronoi      do not draw the Voronoi cells");
    writeln("  -q, --query X,Y       report the cell that contains X,Y");
    writeln("                        or the nearest cell when none does");
    writeln("      --stats            print cell areas and the largest cell");
    writeln("  -h, --help            show this help and exit");
    writeln();
    writeln("The point file has one point per line: two numbers separated");
    writeln("by whitespace. Lines starting with '#' are ignored.");
}
