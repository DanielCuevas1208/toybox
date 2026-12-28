module mesamapper.area;

import std.math : abs;
import mesamapper.points;
import mesamapper.delaunay;
import mesamapper.voronoi;

/// Signed area of a polygon, in data units.
/// The value is positive for counterclockwise order.
double signedPolygonArea(const(Point)[] poly) pure nothrow @safe @nogc
{
    if (poly.length < 3)
        return 0;
    double sum = 0;
    foreach (i, pi; poly)
    {
        Point pj = poly[(i + 1) % poly.length];
        sum += pi.x * pj.y - pj.x * pi.y;
    }
    return sum / 2;
}

/// Area of a polygon. The result is always positive.
double polygonArea(const(Point)[] poly) pure nothrow @safe @nogc
{
    return abs(signedPolygonArea(poly));
}

/// Centroid of a polygon, weighted by area.
/// A degenerate polygon uses the mean of its vertices instead.
Point polygonCentroid(const(Point)[] poly) pure nothrow @safe @nogc
{
    if (poly.length == 0)
        return Point(0, 0);
    double a = signedPolygonArea(poly);
    if (abs(a) < 1e-12)
    {
        double sx = 0, sy = 0;
        foreach (p; poly)
        {
            sx += p.x;
            sy += p.y;
        }
        return Point(sx / poly.length, sy / poly.length);
    }
    double cx = 0, cy = 0;
    foreach (i, pi; poly)
    {
        Point pj = poly[(i + 1) % poly.length];
        double cross = pi.x * pj.y - pj.x * pi.y;
        cx += (pi.x + pj.x) * cross;
        cy += (pi.y + pj.y) * cross;
    }
    return Point(cx / (6 * a), cy / (6 * a));
}

/// Area of a Voronoi cell, in data units.
double cellArea(VoronoiCell cell) pure nothrow @safe @nogc
{
    return polygonArea(cell.polygon);
}

/// Centroid of a Voronoi cell.
Point cellCentroid(VoronoiCell cell) pure nothrow @safe @nogc
{
    return polygonCentroid(cell.polygon);
}

/// Sum of the areas of all cells.
double diagramArea(VoronoiDiagram vd) pure nothrow @safe @nogc
{
    double total = 0;
    foreach (cell; vd.cells)
        total += cellArea(cell);
    return total;
}

/// Index of the cell with the largest area, or -1 when there are no cells.
int indexOfLargestCell(VoronoiDiagram vd) pure nothrow @safe @nogc
{
    if (vd.cells.length == 0)
        return -1;
    int best = 0;
    double bestArea = cellArea(vd.cells[0]);
    foreach (i, cell; vd.cells[1 .. $])
    {
        double a = cellArea(cell);
        if (a > bestArea)
        {
            bestArea = a;
            best = cast(int) (i + 1);
        }
    }
    return best;
}

unittest
{
    // A unit square in counterclockwise order.
    Point[] ccw = [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)];
    assert(abs(signedPolygonArea(ccw) - 4) < 1e-12);
    assert(abs(polygonArea(ccw) - 4) < 1e-12);
    assert(polygonCentroid(ccw) == Point(1, 1));

    // The clockwise order has a negative signed area.
    Point[] cw = [Point(0, 0), Point(0, 2), Point(2, 2), Point(2, 0)];
    assert(abs(signedPolygonArea(cw) + 4) < 1e-12);
    assert(abs(polygonArea(cw) - 4) < 1e-12);
    assert(polygonCentroid(cw) == Point(1, 1));
}

unittest
{
    // A right triangle with base 3 and height 2.
    Point[] tri = [Point(0, 0), Point(3, 0), Point(0, 2)];
    assert(abs(polygonArea(tri) - 3) < 1e-12);
    Point c = polygonCentroid(tri);
    assert(abs(c.x - 1) < 1e-12);
    assert(abs(c.y - 2.0 / 3) < 1e-12);
}

unittest
{
    // A concave polygon keeps a correct area.
    Point[] concave = [Point(0, 0), Point(3, 0), Point(3, 3),
                       Point(1.5, 1.5), Point(0, 3)];
    assert(abs(polygonArea(concave) - 6.75) < 1e-12);
}

unittest
{
    // A degenerate polygon has zero area and a vertex-mean centroid.
    Point[] line = [Point(0, 0), Point(1, 0), Point(2, 0)];
    assert(signedPolygonArea(line) == 0);
    assert(polygonArea(line) == 0);
    assert(polygonCentroid(line) == Point(1, 0));
}

unittest
{
    // Empty polygons answer with zero area and the origin.
    assert(signedPolygonArea([]) == 0);
    assert(polygonArea([]) == 0);
    assert(polygonCentroid([]) == Point(0, 0));
}

unittest
{
    // Corner cells own one quadrant each and tile the clip box.
    Point[] pts = [Point(-1, -1), Point(1, -1), Point(1, 1), Point(-1, 1)];
    Triangulation tri = triangulate(pts);
    VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
    assert(vd.cells.length == 4);
    assert(abs(diagramArea(vd) - 4.84) < 1e-6);

    int best = indexOfLargestCell(vd);
    assert(best >= 0);
    double largest = cellArea(vd.cells[best]);
    foreach (cell; vd.cells)
        assert(cellArea(cell) <= largest + 1e-12);

    foreach (cell; vd.cells)
    {
        Point site = vd.points[cell.site];
        if (site == Point(-1, -1))
        {
            assert(abs(cellArea(cell) - 1.21) < 1e-6);
            Point c = cellCentroid(cell);
            assert(abs(c.x + 0.55) < 1e-6);
            assert(abs(c.y + 0.55) < 1e-6);
        }
    }
}

unittest
{
    // An empty diagram has zero area and no largest cell.
    VoronoiDiagram empty;
    assert(diagramArea(empty) == 0);
    assert(indexOfLargestCell(empty) == -1);
}
