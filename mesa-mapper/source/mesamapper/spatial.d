module mesamapper.spatial;

import std.algorithm : max;
import std.math : abs, floor, sqrt;
import mesamapper.points;
import mesamapper.polygon;

/// A uniform grid that maps a query point to candidate polygons.
///
/// Build the index once, then use `containingIndex` for fast
/// point-in-polygon queries. The index stores polygon indices
/// keyed by the grid cell that their bounding box covers.
struct GridIndex
{
    private Point _lower;
    private Point _upper;
    private double _cellSize;
    private bool _built;
    private int[][size_t] _buckets;
    private int _minCx;
    private int _maxCx;
    private int _minCy;
    private int _maxCy;

    /// Build the index over a set of polygons.
    void build(Point[][] polygons)
    {
        _buckets = null;
        _built = true;
        if (polygons.length == 0)
            return;

        double minX, minY, maxX, maxY;
        polygonBounds(polygons[0], minX, minY, maxX, maxY);
        foreach (poly; polygons[1 .. $])
        {
            double ax, ay, bx, by;
            polygonBounds(poly, ax, ay, bx, by);
            if (ax < minX)
                minX = ax;
            if (ay < minY)
                minY = ay;
            if (bx > maxX)
                maxX = bx;
            if (by > maxY)
                maxY = by;
        }

        double spanX = maxX - minX;
        double spanY = maxY - minY;
        double span = max(spanX, spanY);
        double cellCount = max(1.0, sqrt(cast(double) polygons.length) * 4);
        _cellSize = span / cellCount;
        if (_cellSize <= 0)
            _cellSize = 1;

        _lower = Point(minX - _cellSize / 2, minY - _cellSize / 2);
        _upper = Point(maxX + _cellSize / 2, maxY + _cellSize / 2);

        foreach (i, poly; polygons)
        {
            polygonBounds(poly, minX, minY, maxX, maxY);
            int c0x = cast(int) floor((minX - _lower.x) / _cellSize);
            int c1x = cast(int) floor((maxX - _lower.x) / _cellSize);
            int c0y = cast(int) floor((minY - _lower.y) / _cellSize);
            int c1y = cast(int) floor((maxY - _lower.y) / _cellSize);
            if (i == 0)
            {
                _minCx = c0x;
                _maxCx = c1x;
                _minCy = c0y;
                _maxCy = c1y;
            }
            else
            {
                _minCx = _minCx < c0x ? _minCx : c0x;
                _maxCx = _maxCx > c1x ? _maxCx : c1x;
                _minCy = _minCy < c0y ? _minCy : c0y;
                _maxCy = _maxCy > c1y ? _maxCy : c1y;
            }
            foreach (cx; c0x .. c1x + 1)
                foreach (cy; c0y .. c1y + 1)
                    _buckets[cellKey(cx, cy)] ~= cast(int) i;
        }
    }

    /// Candidate polygon indices for a query point.
    int[] candidates(Point p) const
    {
        if (!_built)
            return [];
        int cx = cast(int) floor((p.x - _lower.x) / _cellSize);
        int cy = cast(int) floor((p.y - _lower.y) / _cellSize);
        if (auto bucket = cellKey(cx, cy) in _buckets)
            return (*bucket).dup;
        return [];
    }

    /// Index of the polygon that contains the point, or -1.
    int containingIndex(Point p, Point[][] polygons) const
    {
        foreach (i; candidates(p))
            if (pointInPolygon(p, polygons[i]))
                return i;
        return -1;
    }

    /// Index of the polygon nearest to the query point, or -1.
    ///
    /// Distance is measured to the polygon boundary. A point inside a
    /// polygon has distance zero, so that polygon is the answer.
    /// The grid prunes the search: cells are visited in expanding rings
    /// around the query cell, and the search stops when the ring bound
    /// exceeds the best distance found.
    int nearestIndex(Point p, Point[][] polygons) const
    {
        if (!_built || polygons.length == 0)
            return -1;
        int qcx = cast(int) floor((p.x - _lower.x) / _cellSize);
        int qcy = cast(int) floor((p.y - _lower.y) / _cellSize);
        double best = double.infinity;
        int bestIdx = -1;
        int maxK = max(max(qcx - _minCx, _maxCx - qcx),
                       max(qcy - _minCy, _maxCy - qcy));

        void checkCell(int cx, int cy)
        {
            if (auto bucket = cellKey(cx, cy) in _buckets)
                foreach (idx; *bucket)
                {
                    double d = pointToPolygonDistanceSquared(p, polygons[idx]);
                    if (d < best)
                    {
                        best = d;
                        bestIdx = idx;
                    }
                }
        }

        foreach (k; 0 .. maxK + 1)
        {
            if (k == 0)
                checkCell(qcx, qcy);
            else
            {
                foreach (x; qcx - k .. qcx + k + 1)
                {
                    checkCell(x, qcy - k);
                    checkCell(x, qcy + k);
                }
                foreach (y; qcy - k + 1 .. qcy + k)
                {
                    checkCell(qcx - k, y);
                    checkCell(qcx + k, y);
                }
            }
            if (best <= cast(double) k * k * _cellSize * _cellSize)
                break;
        }
        return bestIdx;
    }

    private size_t cellKey(int cx, int cy) const pure nothrow @safe @nogc
    {
        return (cast(size_t) cx << 32) | cast(size_t) cy;
    }
}

unittest
{
    // Two separated polygons.
    Point[][] polys = [
        [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)],
        [Point(5, 5), Point(7, 5), Point(7, 7), Point(5, 7)],
    ];
    GridIndex idx;
    idx.build(polys);
    assert(idx.containingIndex(Point(1, 1), polys) == 0);
    assert(idx.containingIndex(Point(6, 6), polys) == 1);
    assert(idx.containingIndex(Point(3, 3), polys) == -1);
}

unittest
{
    // Grid results match a brute-force scan.
    Point[][] polys = [
        [Point(0, 0), Point(3, 0), Point(3, 2), Point(0, 2)],
        [Point(1, 1), Point(2, 1), Point(2, 3), Point(1, 3)],
        [Point(4, 0), Point(6, 0), Point(5, 2)],
    ];
    GridIndex idx;
    idx.build(polys);
    foreach (i; 0 .. 10)
    {
        foreach (j; 0 .. 10)
        {
            Point p = Point(i * 0.6, j * 0.6);
            int expected = -1;
            foreach (k, poly; polys)
                if (pointInPolygon(p, poly))
                {
                    expected = cast(int) k;
                    break;
                }
            assert(idx.containingIndex(p, polys) == expected,
                   "mismatch at " ~ p.toString());
        }
    }
}

unittest
{
    // Empty index answers no queries.
    GridIndex idx;
    Point[][] polys;
    idx.build(polys);
    assert(idx.containingIndex(Point(0, 0), polys) == -1);
}

unittest
{
    // Two separated polygons: each query picks the nearer one.
    Point[][] polys = [
        [Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)],
        [Point(5, 5), Point(7, 5), Point(7, 7), Point(5, 7)],
    ];
    GridIndex idx;
    idx.build(polys);
    assert(idx.nearestIndex(Point(1, 1), polys) == 0);
    assert(idx.nearestIndex(Point(6, 6), polys) == 1);
    assert(idx.nearestIndex(Point(3.4, 3.4), polys) == 0);
    assert(idx.nearestIndex(Point(3.6, 3.6), polys) == 1);
}

unittest
{
    // A point inside a polygon is nearest to that polygon.
    Point[][] polys = [
        [Point(0, 0), Point(3, 0), Point(3, 3), Point(0, 3)],
        [Point(4, 4), Point(6, 4), Point(5, 6)],
    ];
    GridIndex idx;
    idx.build(polys);
    assert(idx.nearestIndex(Point(1, 2), polys) == 0);
    assert(idx.nearestIndex(Point(5.5, 4.5), polys) == 1);
}

unittest
{
    // Grid answers match a brute-force scan across the plane.
    Point[][] polys = [
        [Point(0, 0), Point(3, 0), Point(3, 2), Point(0, 2)],
        [Point(1, 1), Point(2, 1), Point(2, 3), Point(1, 3)],
        [Point(4, 0), Point(6, 0), Point(5, 2)],
        [Point(5, 4), Point(7, 4), Point(7, 6), Point(5, 6)],
    ];
    GridIndex idx;
    idx.build(polys);
    foreach (i; 0 .. 20)
    {
        foreach (j; 0 .. 20)
        {
            Point p = Point(i * 0.4 - 0.2, j * 0.4 - 0.2);
            int got = idx.nearestIndex(p, polys);
            assert(got >= 0, "no answer at " ~ p.toString());
            double dGrid = pointToPolygonDistanceSquared(p, polys[got]);
            double dBrute = double.infinity;
            foreach (poly; polys)
            {
                double d = pointToPolygonDistanceSquared(p, poly);
                if (d < dBrute)
                    dBrute = d;
            }
            assert(abs(dGrid - dBrute) < 1e-9,
                   "nearest mismatch at " ~ p.toString());
        }
    }
}

unittest
{
    // A long polygon spans many grid cells. The nearest answer still
    // matches a brute-force scan, even for points far away.
    Point[] longRect;
    foreach (i; 0 .. 50)
        longRect ~= Point(i * 2.0, 0);
    foreach_reverse (i; 0 .. 50)
        longRect ~= Point(i * 2.0, 1);
    Point[] dot = [Point(5, 10), Point(6, 10), Point(5, 11)];
    Point[][] polys = [dot, longRect];
    GridIndex idx;
    idx.build(polys);
    foreach (i; 0 .. 25)
    {
        Point p = Point(i * 4.0, 20.0);
        int got = idx.nearestIndex(p, polys);
        assert(got >= 0, "no answer at " ~ p.toString());
        double dGrid = pointToPolygonDistanceSquared(p, polys[got]);
        double dDot = pointToPolygonDistanceSquared(p, dot);
        double dRect = pointToPolygonDistanceSquared(p, longRect);
        double expected = dDot < dRect ? dDot : dRect;
        assert(abs(dGrid - expected) < 1e-9,
               "nearest mismatch at " ~ p.toString());
    }
}

unittest
{
    // A query far from the grid still finds the only polygon.
    Point[][] polys = [[Point(0, 0), Point(2, 0), Point(2, 2), Point(0, 2)]];
    GridIndex idx;
    idx.build(polys);
    assert(idx.nearestIndex(Point(100, 100), polys) == 0);
}

unittest
{
    // An empty index has no nearest polygon.
    GridIndex idx;
    Point[][] polys;
    idx.build(polys);
    assert(idx.nearestIndex(Point(0, 0), polys) == -1);
}
