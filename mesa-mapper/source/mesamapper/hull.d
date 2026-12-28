module mesamapper.hull;

import std.array : popBack;
import std.algorithm : sort;
import mesamapper.points;
import mesamapper.geometry;

/// Indices of the points that form the convex hull boundary, in CCW order.
/// Boundary points that sit on a straight edge are kept.
int[] convexHullIndices(Point[] points)
{
    if (points.length == 0)
        return [];
    if (points.length == 1)
        return [0];
    if (points.length == 2)
        return [0, 1];

    int[] order;
    foreach (int i; 0 .. cast(int) points.length)
        order ~= i;
    order.sort!((a, b) => points[a].opCmp(points[b]) < 0);

    int[] uniq;
    foreach (i; order)
    {
        if (uniq.length == 0 || points[uniq[$-1]] != points[i])
            uniq ~= i;
    }
    order = uniq;

    if (order.length == 1)
        return [order[0]];

    Point[] uniqPts;
    foreach (i; order)
        uniqPts ~= points[i];
    if (areCollinear(uniqPts))
        return [order[0], order[$-1]];

    int[] lower;
    foreach (i; order)
    {
        while (lower.length >= 2 &&
               orient(points[lower[$-2]], points[lower[$-1]], points[i]) < 0)
            lower.popBack();
        lower ~= i;
    }

    int[] upper;
    foreach_reverse (i; order)
    {
        while (upper.length >= 2 &&
               orient(points[upper[$-2]], points[upper[$-1]], points[i]) < 0)
            upper.popBack();
        upper ~= i;
    }

    lower.popBack();
    upper.popBack();
    return lower ~ upper;
}

/// The convex hull as a polygon, in CCW order.
Point[] convexHull(Point[] points)
{
    int[] idx = convexHullIndices(points);
    Point[] result;
    foreach (i; idx)
        result ~= points[i];
    return result;
}

unittest
{
    Point[] square = [Point(0, 0), Point(1, 0), Point(1, 1), Point(0, 1)];
    Point[] hull = convexHull(square);
    assert(hull.length == 4);
}

unittest
{
    // The boundary keeps collinear edge points.
    Point[] pts = [Point(0, 0), Point(1, 0), Point(2, 0), Point(2, 1),
                   Point(2, 2), Point(0, 2)];
    Point[] hull = convexHull(pts);
    assert(hull.length == 6);
    assert(hull[0] == Point(0, 0));
    assert(hull[1] == Point(1, 0));
    assert(hull[2] == Point(2, 0));
}

unittest
{
    // Collinear input collapses to the two extremes.
    Point[] pts = [Point(0, 0), Point(1, 1), Point(2, 2), Point(3, 3)];
    Point[] hull = convexHull(pts);
    assert(hull.length == 2);
    assert(hull[0] == Point(0, 0));
    assert(hull[1] == Point(3, 3));
}

unittest
{
    // Duplicate points do not break the hull.
    Point[] pts = [Point(0, 0), Point(0, 0), Point(1, 0), Point(0, 1)];
    Point[] hull = convexHull(pts);
    assert(hull.length == 3);
}

unittest
{
    // Random point set: every point lies on or inside the hull.
    Point[] pts = [Point(2, 3), Point(5, 1), Point(8, 4), Point(4, 7),
                   Point(1, 5), Point(6, 5), Point(3, 2), Point(7, 8)];
    Point[] hull = convexHull(pts);
    assert(hull.length >= 3);
    foreach (i; 0 .. hull.length)
    {
        Point a = hull[i];
        Point b = hull[(i + 1) % hull.length];
        assert(orient(a, b, hull[(i + 2) % hull.length]) >= -1e-9);
        foreach (p; pts)
            assert(orient(a, b, p) >= -1e-9);
    }
}
