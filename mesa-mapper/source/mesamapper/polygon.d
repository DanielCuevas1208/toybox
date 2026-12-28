module mesamapper.polygon;

import std.math : abs;
import mesamapper.points;

/// True when the point is inside the polygon, using the even-odd rule.
/// Points exactly on the boundary count as outside.
bool pointInPolygon(Point p, const(Point)[] poly)
{
    if (poly.length < 3)
        return false;
    bool inside = false;
    size_t j = poly.length - 1;
    foreach (i, pi; poly)
    {
        if ((pi.y > p.y) != (poly[j].y > p.y) &&
            p.x < (poly[j].x - pi.x) * (p.y - pi.y) / (poly[j].y - pi.y) + pi.x)
            inside = !inside;
        j = i;
    }
    return inside;
}

/// True when the point is inside the polygon.
/// The point counts as inside when it lies within `eps` of an edge.
bool pointInPolygonEps(Point p, const(Point)[] poly, double eps)
{
    if (pointInPolygon(p, poly))
        return true;
    foreach (i, pi; poly)
    {
        Point pj = poly[(i + 1) % poly.length];
        if (pointSegmentDistanceSquared(p, pi, pj) <= eps * eps)
            return true;
    }
    return false;
}

/// Squared distance from a point to a segment.
double pointSegmentDistanceSquared(Point p, Point a, Point b)
    pure nothrow @safe @nogc
{
    double abx = b.x - a.x;
    double aby = b.y - a.y;
    double ab2 = abx * abx + aby * aby;
    if (ab2 <= 0)
        return distanceSquared(p, a);
    double t = ((p.x - a.x) * abx + (p.y - a.y) * aby) / ab2;
    if (t < 0)
        t = 0;
    if (t > 1)
        t = 1;
    Point q = Point(a.x + t * abx, a.y + t * aby);
    return distanceSquared(p, q);
}

/// Squared distance from a point to a polygon.
/// Returns 0 when the point lies inside the polygon.
/// An empty polygon answers with positive infinity.
double pointToPolygonDistanceSquared(Point p, const(Point)[] poly)
{
    if (poly.length == 0)
        return double.infinity;
    if (pointInPolygon(p, poly))
        return 0;
    double best = double.infinity;
    foreach (i, pi; poly)
    {
        Point pj = poly[(i + 1) % poly.length];
        double d = pointSegmentDistanceSquared(p, pi, pj);
        if (d < best)
            best = d;
    }
    return best;
}

/// Bounding box of a polygon.
void polygonBounds(const(Point)[] poly, out double minX, out double minY,
                   out double maxX, out double maxY)
{
    if (poly.length == 0)
    {
        minX = minY = maxX = maxY = 0;
        return;
    }
    minX = maxX = poly[0].x;
    minY = maxY = poly[0].y;
    foreach (p; poly[1 .. $])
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
}

unittest
{
    Point[] square = [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)];
    assert(pointInPolygon(Point(1, 1), square));
    assert(!pointInPolygon(Point(3, 1), square));
    assert(!pointInPolygon(Point(1, 3), square));
    assert(!pointInPolygon(Point(1, 2), square));
}

unittest
{
    // A concave polygon.
    Point[] poly = [Point(0, 0), Point(3, 0), Point(3, 3), Point(1.5, 1.5), Point(0, 3)];
    assert(pointInPolygon(Point(1, 1), poly));
    assert(!pointInPolygon(Point(1.5, 2.8), poly));
}

unittest
{
    // The epsilon variant counts boundary points as inside.
    Point[] square = [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)];
    assert(pointInPolygonEps(Point(1, 2), square, 1e-9));
    assert(pointInPolygonEps(Point(0, 1), square, 1e-9));
    assert(!pointInPolygonEps(Point(1, 2.5), square, 1e-9));
}

unittest
{
    // Point-to-segment distances.
    Point a = Point(0, 0);
    Point b = Point(2, 0);
    assert(pointSegmentDistanceSquared(Point(1, 0), a, b) < 1e-18);
    assert(abs(pointSegmentDistanceSquared(Point(1, 2), a, b) - 4) < 1e-12);
    assert(abs(pointSegmentDistanceSquared(Point(-1, 1), a, b) - 2) < 1e-12);

    double minX, minY, maxX, maxY;
    polygonBounds([Point(1, 2), Point(5, 4), Point(3, 8)], minX, minY, maxX, maxY);
    assert(minX == 1 && maxX == 5 && minY == 2 && maxY == 8);
}

unittest
{
    Point[] square = [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)];
    assert(pointToPolygonDistanceSquared(Point(1, 1), square) == 0);
    assert(abs(pointToPolygonDistanceSquared(Point(3, 1), square) - 1) < 1e-12);
    assert(abs(pointToPolygonDistanceSquared(Point(1, 3), square) - 1) < 1e-12);
    assert(abs(pointToPolygonDistanceSquared(Point(3, 3), square) - 2) < 1e-12);
}

unittest
{
    // Points on the boundary have zero distance.
    Point[] square = [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)];
    assert(pointToPolygonDistanceSquared(Point(0, 1), square) == 0);
    assert(pointToPolygonDistanceSquared(Point(1, 2), square) == 0);
}

unittest
{
    // A concave polygon keeps correct distances.
    Point[] poly = [Point(0, 0), Point(3, 0), Point(3, 3), Point(1.5, 1.5), Point(0, 3)];
    assert(pointToPolygonDistanceSquared(Point(1, 1), poly) == 0);
    assert(abs(pointToPolygonDistanceSquared(Point(0, 5), poly) - 4) < 1e-12);
    assert(pointToPolygonDistanceSquared(Point(1.5, 2.8), poly) > 0);
}

unittest
{
    // An empty polygon answers with positive infinity.
    assert(pointToPolygonDistanceSquared(Point(0, 0), []) == double.infinity);
}
