module mesamapper.svg;

import std.algorithm : endsWith, startsWith;
import std.array : appender;
import std.conv : to;
import std.format : format;
import std.string : indexOf, split;
import mesamapper.points;
import mesamapper.delaunay;
import mesamapper.voronoi;
import mesamapper.hull;

/// Rendering options for the SVG output.
struct SvgOptions
{
    double width = 900;
    double height = 700;
    double margin = 48;
    bool drawSites = true;
    bool drawHull = true;
    bool drawDelaunay = true;
    bool drawVoronoi = true;
}

/// Render the triangulation, hull, and Voronoi diagram as an SVG document.
/// The y axis is flipped so the output matches standard map orientation.
string renderSvg(Point[] points, Point[] hull, Triangle[] triangles,
                 VoronoiDiagram voronoi, const SvgOptions o = SvgOptions.init)
{
    auto buf = appender!string();
    buf.put(format(`<svg xmlns="http://www.w3.org/2000/svg" width="%.0f" height="%.0f" viewBox="0 0 %.0f %.0f">`,
                   o.width, o.height, o.width, o.height));
    buf.put(format(`<rect width="%.0f" height="%.0f" fill="#ffffff"/>`, o.width, o.height));

    if (points.length == 0)
    {
        buf.put(`<text x="20" y="30" font-family="sans-serif" font-size="16">No points to draw.</text>`);
        buf.put(`</svg>`);
        return buf.data;
    }

    double minX = points[0].x, maxX = points[0].x;
    double minY = points[0].y, maxY = points[0].y;
    foreach (p; points[1 .. $])
    {
        if (p.x < minX)
            minX = p.x;
        if (p.x > maxX)
            maxX = p.x;
        if (p.y < minY)
            minY = p.y;
        if (p.y > maxY)
            maxY = p.y;
    }
    double spanX = maxX - minX;
    double spanY = maxY - minY;
    if (spanX <= 0)
        spanX = 1;
    if (spanY <= 0)
        spanY = 1;
    double availX = o.width - 2 * o.margin;
    double availY = o.height - 2 * o.margin;
    double scale = availX / spanX < availY / spanY ? availX / spanX : availY / spanY;
    double usedX = spanX * scale;
    double usedY = spanY * scale;
    double offsetX = o.margin + (availX - usedX) / 2;
    double offsetY = o.margin + (availY - usedY) / 2;

    string px(double x) => format("%.2f", offsetX + (x - minX) * scale);
    string py(double y) => format("%.2f", o.height - offsetY - (y - minY) * scale);

    // Voronoi cells.
    if (o.drawVoronoi && voronoi.cells.length > 0)
    {
        buf.put(`<g id="voronoi" fill="#e8eef7" stroke="#b9cbe4" stroke-width="1">`);
        foreach (cell; voronoi.cells)
        {
            string pts;
            foreach (p; cell.polygon)
                pts ~= format("%s,%s ", px(p.x), py(p.y));
            buf.put(format(`<polygon points="%s"/>`, pts));
        }
        buf.put(`</g>`);
    }

    // Delaunay edges.
    if (o.drawDelaunay)
    {
        buf.put(`<g id="delaunay" fill="none" stroke="#c9d3dd" stroke-width="1">`);
        foreach (t; triangles)
        {
            Point a = points[t.a], b = points[t.b], c = points[t.c];
            buf.put(format(`<path d="M %s %s L %s %s L %s %s Z"/>`,
                           px(a.x), py(a.y), px(b.x), py(b.y), px(c.x), py(c.y)));
        }
        buf.put(`</g>`);
    }

    // Convex hull.
    if (o.drawHull && hull.length > 0)
    {
        buf.put(`<g id="hull" fill="none" stroke="#1f4e79" stroke-width="2.5" stroke-linejoin="round">`);
        string d;
        foreach (i, p; hull)
        {
            if (i == 0)
                d ~= format("M %s %s", px(p.x), py(p.y));
            else
                d ~= format(" L %s %s", px(p.x), py(p.y));
        }
        d ~= " Z";
        buf.put(format(`<path d="%s"/>`, d));
        buf.put(`</g>`);
    }

    // Sites.
    if (o.drawSites)
    {
        buf.put(`<g id="sites" fill="#2b2b2b">`);
        foreach (p; points)
            buf.put(format(`<circle cx="%s" cy="%s" r="3.2"/>`, px(p.x), py(p.y)));
        buf.put(`</g>`);
    }

    buf.put(format(`<text x="%.0f" y="%.0f" font-family="sans-serif" font-size="13" fill="#555555">`,
                   o.width - 20, o.height - 10));
    buf.put(format(`Points: %d   Triangles: %d   Hull: %d   Voronoi cells: %d`,
                   points.length, triangles.length, hull.length, voronoi.cells.length));
    buf.put(`</text>`);

    buf.put(`</svg>`);
    return buf.data;
}

unittest
{
    Point[] pts = [Point(0, 0), Point(2, 0), Point(1, 1.6), Point(0.4, 2.2)];
    Point[] hull = convexHull(pts);
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    string svg = renderSvg(tri.points, hull, tri.triangles, vd);
    assert(svg.startsWith("<svg"));
    assert(svg.endsWith("</svg>"));
    assert(svg.indexOf("polygon") != -1);
    assert(svg.indexOf("circle") != -1);
    assert(svg.indexOf("Points:") != -1);
}

unittest
{
    // The empty set renders a minimal document.
    string svg = renderSvg([], [], [], VoronoiDiagram.init);
    assert(svg.startsWith("<svg"));
    assert(svg.indexOf("No points") != -1);
}

unittest
{
    // Option flags remove layers.
    Point[] pts = [Point(0, 0), Point(2, 0), Point(0, 2)];
    Triangulation tri = triangulate(pts);
    Point[] hull = convexHull(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    SvgOptions o;
    o.drawSites = false;
    o.drawDelaunay = false;
    o.drawHull = false;
    o.drawVoronoi = false;
    string svg = renderSvg(tri.points, hull, tri.triangles, vd, o);
    assert(svg.indexOf("circle") == -1);
    assert(svg.indexOf("polygon") == -1);
    assert(svg.indexOf("<path") == -1);
}

unittest
{
    // Every polygon point pair is separated and parseable.
    Point[] pts = [Point(0, 0), Point(3, 0), Point(1, 2), Point(2, 3), Point(0, 3)];
    Triangulation tri = triangulate(pts);
    Point[] hull = convexHull(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    string svg = renderSvg(tri.points, hull, tri.triangles, vd);
    size_t pos = 0;
    while (true)
    {
        size_t start = svg.indexOf("<polygon points=\"", pos);
        if (start == size_t.max)
            break;
        start += "<polygon points=\"".length;
        size_t end = svg.indexOf("\"", start);
        string body = svg[start .. end];
        assert(body.length > 0);
        auto pairs = body.split();
        assert(pairs.length >= 3);
        foreach (pair; pairs)
        {
            assert(pair.length > 0);
            auto nums = pair.split(",");
            assert(nums.length == 2);
            nums[0].to!double;
            nums[1].to!double;
        }
        pos = end + 1;
    }
}
