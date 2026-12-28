module mesamapper.geometry;

import std.math : abs;
import mesamapper.points;

/// Signed area of the parallelogram spanned by (b - a) and (c - a).
double orient(Point a, Point b, Point c) pure nothrow @safe @nogc
{
    return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);
}

/// Determinant of the in-circle test for points a, b, c, d.
/// The sign is meaningful when a, b, c are in counterclockwise order.
double inCircle(Point a, Point b, Point c, Point d) pure nothrow @safe @nogc
{
    double adx = a.x - d.x, ady = a.y - d.y;
    double bdx = b.x - d.x, bdy = b.y - d.y;
    double cdx = c.x - d.x, cdy = c.y - d.y;
    double ad2 = adx * adx + ady * ady;
    double bd2 = bdx * bdx + bdy * bdy;
    double cd2 = cdx * cdx + cdy * cdy;
    return adx * (bdy * cd2 - bd2 * cdy)
         - ady * (bdx * cd2 - bd2 * cdx)
         + ad2 * (bdx * cdy - bdy * cdx);
}

/// Circumcenter of the triangle abc.
Point circumcenter(Point a, Point b, Point c)
{
    double d = 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y));
    double a2 = a.x * a.x + a.y * a.y;
    double b2 = b.x * b.x + b.y * b.y;
    double c2 = c.x * c.x + c.y * c.y;
    double ux = (a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / d;
    double uy = (a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / d;
    return Point(ux, uy);
}

/// True when every point lies on one straight line.
bool areCollinear(Point[] pts)
{
    if (pts.length <= 2)
        return true;
    Point a = pts[0];
    Point b = pts[1];
    double scale = 1.0;
    foreach (p; pts)
    {
        double m = abs(p.x) > abs(p.y) ? abs(p.x) : abs(p.y);
        if (m > scale)
            scale = m;
    }
    const double tol = 1e-9 * (1 + scale * scale);
    foreach (p; pts[2 .. $])
        if (abs(orient(a, b, p)) > tol)
            return false;
    return true;
}

unittest
{
    Point a = Point(0, 0);
    Point b = Point(1, 0);
    Point c = Point(1, 1);
    Point d = Point(2, 0);
    assert(orient(a, b, c) > 0);
    assert(orient(a, b, d) == 0);
    assert(orient(a, c, b) < 0);
}

unittest
{
    // Circumcenter of a right triangle is the midpoint of the hypotenuse.
    Point a = Point(0, 0);
    Point b = Point(2, 0);
    Point c = Point(0, 2);
    Point cc = circumcenter(a, b, c);
    assert(abs(cc.x - 1) < 1e-9);
    assert(abs(cc.y - 1) < 1e-9);
}

unittest
{
    // d lies inside the circle through a, b, c.
    Point a = Point(0, 0);
    Point b = Point(2, 0);
    Point c = Point(0, 2);
    Point d = Point(1, 1);
    Point e = Point(3, 3);
    assert(inCircle(a, b, c, d) > 0);
    assert(inCircle(a, b, c, e) < 0);
}

unittest
{
    assert(areCollinear([Point(0, 0), Point(1, 1), Point(2, 2)]));
    assert(!areCollinear([Point(0, 0), Point(1, 1), Point(2, 0)]));
}

