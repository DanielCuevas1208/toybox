# Mesa Mapper

[![CI](https://github.com/DanielCuevas1208/mesa-mapper/actions/workflows/ci.yml/badge.svg)](https://github.com/DanielCuevas1208/mesa-mapper/actions)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Language: D](https://img.shields.io/badge/language-D-blue.svg)](https://dlang.org)

See how the same points form a convex hull, a Delaunay triangulation, and a Voronoi diagram. Mesa Mapper computes cell areas and centroids and exports the geometry as SVG.

## Requirements

- A D compiler. Use DMD or LDC.
- dub, the D build tool.

Install both from the D language downloads page:
https://dlang.org/download.html

## Build and test

Run these commands from the project root.

```
dub build
dub test
dub run
```

`dub build` builds the command line tool. `dub test` runs the unit tests.
`dub run` builds and runs the tool with a built-in sample.

## Usage

```
mesa-mapper [options] [points-file]
```

Run without a points file. The tool uses a built-in sample set.

| Option | Purpose |
|---|---|
| `-o, --output FILE` | Write the SVG to FILE. |
| `-s, --size WIDTHxHEIGHT` | Set the image size in pixels. |
| `--no-sites` | Do not draw the input points. |
| `--no-hull` | Do not draw the convex hull. |
| `--no-delaunay` | Do not draw the triangulation. |
| `--no-voronoi` | Do not draw the Voronoi cells. |
| `-q, --query X,Y` | Report the cell that contains X,Y. Report the nearest cell when none does. |
| `--stats` | Print cell areas and the largest cell. |
| `-h, --help` | Show help. |

## Features

- Reads point sets from a text file.
- Builds a convex hull with the monotone chain algorithm.
- Builds a Delaunay triangulation with the Bowyer-Watson algorithm.
- Builds a Voronoi diagram from the triangulation.
- Computes the area and centroid of each cell.
- Finds the largest cell and the covered area.
- Answers point-in-polygon queries through a grid spatial index.
- Finds the nearest cell to any point.
- Writes a layered SVG image.

## Sample output

```
$ mesa-mapper sample/ring.txt -o ring.svg --stats
Source:      sample/ring.txt
Points:      34
Triangles:   42
Hull:        24
Voronoi:     34
SVG written: ring.svg
Cells:       34
Covered area: 3271.84
Largest cell: 160.54 at site (31.62, 53.38)
```

The `sample/` folder holds four point sets. Use them to explore the tool.

## Point file format

One point per line. Write two numbers separated by whitespace. Lines that
start with `#` are comments.

```
# a simple triangle
0.0 0.0
2.0 0.0
0.0 2.0
```

## Library use

Mesa Mapper is also a D library. Import `mesamapper`. Call the geometry
functions directly.

```d
import mesamapper;

Point[] pts = readPointsFile("points.txt");
Point[] hull = convexHull(pts);
Triangulation tri = triangulate(pts);
VoronoiDiagram vd = voronoiDiagram(tri.points, tri.triangles);
string svg = renderSvg(tri.points, hull, tri.triangles, vd);
```

Measure the cells.

```d
import mesamapper;

double area = cellArea(vd.cells[0]);
Point center = cellCentroid(vd.cells[0]);
double total = diagramArea(vd);
int largest = indexOfLargestCell(vd);
```

Query a point with the spatial index.

```d
import mesamapper;

Point[][] cells;
foreach (cell; vd.cells)
    cells ~= cell.polygon;

GridIndex index;
index.build(cells);
int owner = index.containingIndex(Point(50, 35), cells);
int nearest = index.nearestIndex(Point(200, 500), cells);
```

## Architecture

The code lives in `source/mesamapper/`.

| Module | Purpose |
|---|---|
| `points.d` | The Point type, file reading, parsing, deduplication. |
| `geometry.d` | Orientation, in-circle, and circumcenter tests. |
| `hull.d` | Convex hull via the monotone chain. |
| `delaunay.d` | Delaunay triangulation via Bowyer-Watson. |
| `voronoi.d` | Voronoi cells from the triangulation. |
| `polygon.d` | Point-in-polygon and point-to-segment tests. |
| `spatial.d` | Grid index for polygon queries and nearest-cell search. |
| `area.d` | Polygon area, centroid, and cell statistics. |
| `svg.d` | SVG rendering and the view transform. |

`source/app.d` is the command line entry point.

## Limitations

- Identical point coordinates are deduplicated.
- Collinear point sets produce a degenerate triangulation.
- Collinear sets produce no bounded Voronoi cells.
- The in-circle test uses a tolerance. Near-degenerate data can produce thin
  triangles.
- Areas and centroids use data units, not pixels.
- A degenerate cell uses the mean of its vertices as the centroid.
- A nearest-cell distance is zero when the point lies inside the cell.
- The tool does not stream very large point sets.

## Test status

`dub test` runs deterministic unit tests. The tests cover the hull, the
triangulation, the Voronoi diagram, polygon queries, the spatial index, cell
areas, nearest-cell search, and the SVG output. A tiling test samples the
plane. It verifies that each sample lies in exactly one Voronoi cell.

The CI workflow builds and tests the project on DMD and LDC.

## Roadmap

Read ROADMAP.md for the complete plan.

This release adds a nearest-cell search to the spatial index. The next work
is constrained triangulations and new output formats.

## License

MIT. See the LICENSE file.
