module mesamapper.delaunay;

import std.algorithm : max;
import std.math : abs;
import mesamapper.hull;
import mesamapper.points;
import mesamapper.geometry;

/// A triangle is three indices into a point array.
struct Triangle
{
    int a;
    int b;
    int c;
}

/// The result of a triangulation.
struct Triangulation
{
    Point[] points;
    Triangle[] triangles;
}

private ulong edgeKey(int u, int v)
{
    size_t a = u < v ? u : v;
    size_t b = u < v ? v : u;
    return (cast(ulong) a << 32) | cast(ulong) b;
}

/// Build a Delaunay triangulation with the Bowyer-Watson algorithm.
/// Duplicate points are removed first.
Triangulation triangulate(Point[] input)
{
    Triangulation result;
    result.points = dedupePoints(input);
    Point[] pts = result.points;
    const size_t n = pts.length;

    if (n < 3)
        return result;

    if (areCollinear(pts))
    {
        foreach (i; 1 .. n - 1)
            result.triangles ~= Triangle(0, cast(int) i, cast(int) i + 1);
        return result;
    }

    double minX = pts[0].x, minY = pts[0].y, maxX = pts[0].x, maxY = pts[0].y;
    foreach (p; pts)
    {
        minX = minX < p.x ? minX : p.x;
        maxX = maxX > p.x ? maxX : p.x;
        minY = minY < p.y ? minY : p.y;
        maxY = maxY > p.y ? maxY : p.y;
    }
    double cx = (minX + maxX) / 2;
    double cy = (minY + maxY) / 2;
    double dmax = max(maxX - minX, maxY - minY) / 2;
    if (dmax <= 0)
        dmax = 1;
    const double k = 40.0;
    Point sa = Point(cx - k * dmax, cy - 2 * k * dmax / 4);
    Point sb = Point(cx, cy + k * dmax);
    Point sc = Point(cx + k * dmax, cy - 2 * k * dmax / 4);

    Point[] work = pts ~ [sa, sb, sc];
    const int wi = cast(int) n;
    Triangle[] tris = [Triangle(wi, wi + 1, wi + 2)];

    double scale = 1.0;
    foreach (p; pts)
    {
        double m = max(abs(p.x), abs(p.y));
        scale = scale > m ? scale : m;
    }
    const double eps = 1e-9 * (1 + scale * scale * scale * scale);

    foreach (pi, p; pts)
    {
        int ci = cast(int) pi;

        bool[] bad = new bool[tris.length];
        foreach (ti, t; tris)
        {
            double o = orient(work[t.a], work[t.b], work[t.c]);
            double det = inCircle(work[t.a], work[t.b], work[t.c], p);
            bool inside = o >= 0 ? det >= -eps : det <= eps;
            if (inside)
                bad[ti] = true;
        }

        ulong[size_t] edgeCount;
        foreach (ti, t; tris)
        {
            if (!bad[ti])
                continue;
            edgeCount[edgeKey(t.a, t.b)]++;
            edgeCount[edgeKey(t.b, t.c)]++;
            edgeCount[edgeKey(t.c, t.a)]++;
        }

        Triangle[] nextTris;
        foreach (ti, t; tris)
            if (!bad[ti])
                nextTris ~= t;
        foreach (ti, t; tris)
        {
            if (!bad[ti])
                continue;
            if (edgeCount[edgeKey(t.a, t.b)] == 1)
                nextTris ~= Triangle(t.a, t.b, ci);
            if (edgeCount[edgeKey(t.b, t.c)] == 1)
                nextTris ~= Triangle(t.b, t.c, ci);
            if (edgeCount[edgeKey(t.c, t.a)] == 1)
                nextTris ~= Triangle(t.c, t.a, ci);
        }
        tris = nextTris;
    }

    foreach (t; tris)
    {
        if (t.a < n && t.b < n && t.c < n)
        {
            if (orient(pts[t.a], pts[t.b], pts[t.c]) < 0)
                result.triangles ~= Triangle(t.a, t.c, t.b);
            else
                result.triangles ~= t;
        }
    }
    return result;
}

/// True when every triangle is non-degenerate and uses valid indices.
bool isValidTriangulation(Point[] points, Triangle[] triangles)
{
    foreach (t; triangles)
    {
        if (t.a < 0 || t.b < 0 || t.c < 0)
            return false;
        if (t.a >= points.length || t.b >= points.length || t.c >= points.length)
            return false;
        if (t.a == t.b || t.b == t.c || t.c == t.a)
            return false;
        if (orient(points[t.a], points[t.b], points[t.c]) <= 0)
            return false;
    }
    return true;
}

unittest
{
    Point[] pts = [Point(0, 0), Point(2, 0), Point(0, 2)];
    Triangulation tri = triangulate(pts);
    assert(tri.triangles.length == 1);
    assert(isValidTriangulation(tri.points, tri.triangles));
}

unittest
{
    // A square with its center: four triangles.
    Point[] pts = [Point(-1, -1), Point(1, -1), Point(1, 1), Point(-1, 1), Point(0, 0)];
    Triangulation tri = triangulate(pts);
    assert(tri.points.length == 5);
    assert(tri.triangles.length == 4);
    assert(isValidTriangulation(tri.points, tri.triangles));
    foreach (t; tri.triangles)
        assert(orient(tri.points[t.a], tri.points[t.b], tri.points[t.c]) > 0);
}

unittest
{
    // The Euler invariant: triangles = 2n - 2 - hullVertices.
    int[] counts;
    void check(Point[] pts)
    {
        Point[] deduped = dedupePoints(pts);
        Triangulation tri = triangulate(pts);
        Point[] hull = convexHull(pts);
        long expected = 2L * deduped.length - 2 - hull.length;
        assert(tri.triangles.length == expected);
    }

    check([Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)]);
    check([Point(0, 0), Point(2, 0), Point(1, 1.5), Point(0.5, 0.3), Point(1.8, 1.2)]);
    check([Point(0, 0), Point(1, 0), Point(2, 0), Point(1, 1)]);
}

unittest
{
    // Delaunay property: no point lies strictly inside a circumcircle.
    Point[] pts = [Point(0.2, 0.7), Point(1.5, 0.1), Point(2.8, 0.9),
                   Point(1.1, 1.6), Point(0.9, 2.3), Point(2.1, 2.7),
                   Point(0.1, 1.2), Point(2.4, 1.8)];
    Triangulation tri = triangulate(pts);
    foreach (t; tri.triangles)
    {
        foreach (p; tri.points)
        {
            if (p == tri.points[t.a] || p == tri.points[t.b] || p == tri.points[t.c])
                continue;
            assert(inCircle(tri.points[t.a], tri.points[t.b], tri.points[t.c], p) <= 1e-9);
        }
    }
}

unittest
{
    // A regular grid produces a valid triangulation with the right size.
    Point[] pts;
    foreach (i; 0 .. 4)
        foreach (j; 0 .. 4)
            pts ~= Point(i, j);
    Triangulation tri = triangulate(pts);
    assert(tri.points.length == 16);
    Point[] hull = convexHull(pts);
    assert(tri.triangles.length == 2L * 16 - 2 - hull.length);
    assert(isValidTriangulation(tri.points, tri.triangles));
}
