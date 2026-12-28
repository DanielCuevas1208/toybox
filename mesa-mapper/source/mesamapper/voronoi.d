module mesamapper.voronoi;

import std.algorithm : sort;
import std.conv : to;
import std.math : atan2, isNaN, sqrt;
import mesamapper.points;
import mesamapper.geometry;
import mesamapper.delaunay;
import mesamapper.hull;
import mesamapper.polygon : pointInPolygon;

/// A Voronoi cell is the region nearest to one site.
/// The polygon is closed and clipped to the diagram bounds.
struct VoronoiCell
{
    int site;
    Point[] polygon;
}

/// The Voronoi diagram of a point set.
struct VoronoiDiagram
{
    Point[] points;
    VoronoiCell[] cells;
}

private struct Box
{
    double minX;
    double minY;
    double maxX;
    double maxY;
}

private ulong edgeKey(int u, int v)
{
    size_t a = u < v ? u : v;
    size_t b = u < v ? v : u;
    return (cast(ulong) a << 32) | cast(ulong) b;
}

private enum ClipSide { left, right, bottom, top }

private bool isInside(Point p, ClipSide side, Box box) pure nothrow @safe @nogc
{
    final switch (side)
    {
        case ClipSide.left:
            return p.x >= box.minX;
        case ClipSide.right:
            return p.x <= box.maxX;
        case ClipSide.bottom:
            return p.y >= box.minY;
        case ClipSide.top:
            return p.y <= box.maxY;
    }
}

private Point intersect(Point a, Point b, ClipSide side, Box box)
    pure nothrow @safe @nogc
{
    final switch (side)
    {
        case ClipSide.left:
            return Point(box.minX, a.y + (b.y - a.y) * (box.minX - a.x) / (b.x - a.x));
        case ClipSide.right:
            return Point(box.maxX, a.y + (b.y - a.y) * (box.maxX - a.x) / (b.x - a.x));
        case ClipSide.bottom:
            return Point(a.x + (b.x - a.x) * (box.minY - a.y) / (b.y - a.y), box.minY);
        case ClipSide.top:
            return Point(a.x + (b.x - a.x) * (box.maxY - a.y) / (b.y - a.y), box.maxY);
    }
}

private Point[] clipHalfPlane(Point[] poly, ClipSide side, Box box)
{
    Point[] result;
    if (poly.length == 0)
        return result;
    foreach (i; 0 .. poly.length)
    {
        Point cur = poly[i];
        Point prev = poly[(i + poly.length - 1) % poly.length];
        bool curIn = isInside(cur, side, box);
        bool prevIn = isInside(prev, side, box);
        if (curIn)
        {
            if (!prevIn)
                result ~= intersect(prev, cur, side, box);
            result ~= cur;
        }
        else if (prevIn)
            result ~= intersect(prev, cur, side, box);
    }
    return result;
}

private Point[] clipToBox(Point[] poly, Box box)
{
    Point[] clipped = poly.dup;
    clipped = clipHalfPlane(clipped, ClipSide.left, box);
    clipped = clipHalfPlane(clipped, ClipSide.right, box);
    clipped = clipHalfPlane(clipped, ClipSide.bottom, box);
    clipped = clipHalfPlane(clipped, ClipSide.top, box);
    return clipped;
}

/// True when the edge (site, other) appears in triangle `t`.
private bool triangleHasEdge(Triangle t, int site, int other)
    pure nothrow @safe @nogc
{
    if (t.a == site)
        return t.b == other || t.c == other;
    if (t.b == site)
        return t.a == other || t.c == other;
    return t.a == other || t.b == other;
}

/// Scale factor that sends a ray far beyond the diagram bounds.
private double farScale(Point n, double diag) pure nothrow @safe @nogc
{
    double len = sqrt(n.x * n.x + n.y * n.y);
    if (len <= 0)
        return 0;
    return 8 * diag / len;
}

/// Build the Voronoi diagram from a Delaunay triangulation.
/// Cells are clipped to the bounding box of the sites, inflated by 5%.
VoronoiDiagram voronoiDiagram(Point[] points, Triangle[] triangles)
{
    VoronoiDiagram result;
    result.points = points.dup;

    if (points.length < 3 || triangles.length == 0)
        return result;

    int[] hullIdx = convexHullIndices(points);
    if (hullIdx.length < 3)
        return result;

    // The outward normal of each hull edge.
    Point[ulong] outward;
    foreach (j; 0 .. hullIdx.length)
    {
        int a = hullIdx[j];
        int b = hullIdx[(j + 1) % hullIdx.length];
        double dx = points[b].x - points[a].x;
        double dy = points[b].y - points[a].y;
        outward[edgeKey(a, b)] = Point(dy, -dx);
    }

    // Bounding box of the sites.
    Box bounds = Box(points[0].x, points[0].y, points[0].x, points[0].y);
    foreach (p; points)
    {
        if (p.x < bounds.minX)
            bounds.minX = p.x;
        if (p.x > bounds.maxX)
            bounds.maxX = p.x;
        if (p.y < bounds.minY)
            bounds.minY = p.y;
        if (p.y > bounds.maxY)
            bounds.maxY = p.y;
    }
    double padX = (bounds.maxX - bounds.minX) * 0.05;
    double padY = (bounds.maxY - bounds.minY) * 0.05;
    if (padX <= 0)
        padX = 1;
    if (padY <= 0)
        padY = 1;
    bounds = Box(bounds.minX - padX, bounds.minY - padY,
                 bounds.maxX + padX, bounds.maxY + padY);
    double diag = sqrt((bounds.maxX - bounds.minX) * (bounds.maxX - bounds.minX) +
                       (bounds.maxY - bounds.minY) * (bounds.maxY - bounds.minY));

    // Circumcenter of every triangle.
    Point[] cc;
    foreach (t; triangles)
        cc ~= circumcenter(points[t.a], points[t.b], points[t.c]);

    // Triangles incident to each site.
    int[][size_t] incident;
    foreach (size_t ti, t; triangles)
    {
        incident[t.a] ~= cast(int) ti;
        incident[t.b] ~= cast(int) ti;
        incident[t.c] ~= cast(int) ti;
    }

    size_t[] sites;
    foreach (site, _; incident)
        sites ~= site;
    sites.sort;

    foreach (site; sites)
    {
        int isite = cast(int) site;
        int[] tis = incident[site].dup;
        Point center = points[isite];

        tis.sort!((x, y) {
            double ax = atan2(cc[x].y - center.y, cc[x].x - center.x);
            double ay = atan2(cc[y].y - center.y, cc[y].x - center.x);
            return ax < ay;
        });

        // Hull edges incident to this site.
        int[] hullVerts;
        foreach (ti; tis)
        {
            Triangle t = triangles[ti];
            if (t.a == isite)
            {
                if ((edgeKey(isite, t.b) in outward) != null)
                    hullVerts ~= t.b;
                if ((edgeKey(isite, t.c) in outward) != null)
                    hullVerts ~= t.c;
            }
            else if (t.b == isite)
            {
                if ((edgeKey(isite, t.a) in outward) != null)
                    hullVerts ~= t.a;
                if ((edgeKey(isite, t.c) in outward) != null)
                    hullVerts ~= t.c;
            }
            else
            {
                if ((edgeKey(isite, t.a) in outward) != null)
                    hullVerts ~= t.a;
                if ((edgeKey(isite, t.b) in outward) != null)
                    hullVerts ~= t.b;
            }
        }

        Point[] poly;
        foreach (ti; tis)
            poly ~= cc[ti];

        if (hullVerts.length == 2)
        {
            // Each hull edge is the sole hull edge of one extreme triangle.
            int pos0 = -1, pos1 = -1;
            foreach (j, ti; tis)
            {
                if (triangleHasEdge(triangles[ti], isite, hullVerts[0]))
                    pos0 = cast(int) j;
                if (triangleHasEdge(triangles[ti], isite, hullVerts[1]))
                    pos1 = cast(int) j;
            }
            int lo = pos0 < pos1 ? pos0 : pos1;
            int hi = pos0 < pos1 ? pos1 : pos0;
            int vLo = pos0 < pos1 ? hullVerts[0] : hullVerts[1];
            int vHi = pos0 < pos1 ? hullVerts[1] : hullVerts[0];

            Point nLo = outward[edgeKey(isite, vLo)];
            Point nHi = outward[edgeKey(isite, vHi)];
            double sLo = farScale(nLo, diag);
            double sHi = farScale(nHi, diag);
            Point ccLo = cc[tis[lo]];
            Point ccHi = cc[tis[hi]];
            poly ~= Point(ccHi.x + nHi.x * sHi, ccHi.y + nHi.y * sHi);
            poly ~= Point(ccLo.x + nLo.x * sLo, ccLo.y + nLo.y * sLo);
        }

        poly = clipToBox(poly, bounds);
        if (poly.length >= 3)
            result.cells ~= VoronoiCell(isite, poly);
    }
    return result;
}

unittest
{
    // Four corner sites own four cells.
    Point[] pts = [Point(-1, -1), Point(1, -1), Point(1, 1), Point(-1, 1)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == 4);
}

unittest
{
    // Every site lies inside its own clipped cell.
    Point[] pts = [Point(0, 0), Point(2, 0), Point(1, 1.6), Point(0.4, 2.2),
                   Point(2.2, 2.4), Point(1.3, 0.8), Point(0.7, 1.1), Point(2.6, 1.2)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == pts.length);
    foreach (cell; vd.cells)
    {
        assert(cell.polygon.length >= 3);
        assert(pointInPolygon(tri.points[cell.site], cell.polygon));
        foreach (p; cell.polygon)
            assert(!isNaN(p.x) && !isNaN(p.y));
    }
}

unittest
{
    // A three-point diagram still produces three cells.
    Point[] pts = [Point(0, 0), Point(3, 0), Point(0, 3)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == 3);
    foreach (cell; vd.cells)
        assert(pointInPolygon(tri.points[cell.site], cell.polygon));
}

unittest
{
    // Collinear sites have no bounded Voronoi cells.
    Point[] pts = [Point(0, 0), Point(1, 0), Point(2, 0)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == 0);
}

unittest
{
    // Cells tile the plane: every sample point inside the site bounds
    // lies in exactly one cell.
    Point[] pts = [Point(0.2, 0.7), Point(1.5, 0.1), Point(2.8, 0.9),
                   Point(1.1, 1.6), Point(0.9, 2.3), Point(2.1, 2.7),
                   Point(0.1, 1.2), Point(2.4, 1.8)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == pts.length);

    foreach (i; 0 .. 24)
    {
        foreach (j; 0 .. 24)
        {
            Point q = Point(0.2 + i * (2.6 / 24), 0.2 + j * (2.4 / 24));
            int hits;
            foreach (cell; vd.cells)
                if (pointInPolygon(q, cell.polygon))
                    hits++;
            assert(hits == 1, "query " ~ q.toString() ~ " hit " ~ hits.to!string);
        }
    }
}
