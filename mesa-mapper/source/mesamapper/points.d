module mesamapper.points;

import std.algorithm : sort;
import std.conv : ConvException, to;
import std.file : readText;
import std.string : split, splitLines, strip;

struct Point
{
    double x;
    double y;

    this(double x, double y) pure nothrow @safe @nogc
    {
        this.x = x;
        this.y = y;
    }

    Point opBinary(string op)(Point other) const pure nothrow @safe @nogc
        if (op == "+" || op == "-")
    {
        return Point(op == "+" ? x + other.x : x - other.x,
                     op == "+" ? y + other.y : y - other.y);
    }

    int opCmp(Point other) const pure nothrow @safe @nogc
    {
        if (x < other.x)
            return -1;
        if (x > other.x)
            return 1;
        if (y < other.y)
            return -1;
        if (y > other.y)
            return 1;
        return 0;
    }

    bool opEquals(Point other) const pure nothrow @safe @nogc
    {
        return x == other.x && y == other.y;
    }

    size_t toHash() const pure nothrow @safe @nogc
    {
        return (cast(size_t) x) * 31 + cast(size_t) y;
    }

    double lengthSquared() const pure nothrow @safe @nogc
    {
        return x * x + y * y;
    }

    string toString() const
    {
        import std.format : format;
        return format("(%s, %s)", x, y);
    }
}

double distanceSquared(Point a, Point b) pure nothrow @safe @nogc
{
    return (a - b).lengthSquared;
}

Point[] parsePoints(string text)
{
    Point[] result;
    foreach (line; text.splitLines)
    {
        auto cleaned = line.strip;
        if (cleaned.length == 0 || cleaned[0] == '#')
            continue;
        auto parts = cleaned.split;
        if (parts.length < 2)
            continue;
        try
        {
            double x = parts[0].to!double;
            double y = parts[1].to!double;
            result ~= Point(x, y);
        }
        catch (ConvException)
        {
            continue;
        }
    }
    return result;
}

Point[] readPointsFile(string path)
{
    return parsePoints(readText(path));
}

Point[] dedupePoints(Point[] input)
{
    Point[] pts = input.dup;
    pts.sort;
    Point[] result;
    foreach (p; pts)
    {
        if (result.length == 0 || result[$-1] != p)
            result ~= p;
    }
    return result;
}

unittest
{
    auto pts = parsePoints("# comment\n1 2\n 3.5 4\n\n-1 -1\nbadline\n");
    assert(pts.length == 3);
    assert(pts[0] == Point(1, 2));
    assert(pts[1] == Point(3.5, 4));
    assert(pts[2] == Point(-1, -1));
}

unittest
{
    auto pts = dedupePoints([Point(1, 1), Point(2, 2), Point(1, 1), Point(0, 0)]);
    assert(pts.length == 3);
    assert(pts[0] == Point(0, 0));
    assert(pts[1] == Point(1, 1));
    assert(pts[2] == Point(2, 2));
}
