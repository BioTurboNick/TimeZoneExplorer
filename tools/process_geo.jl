# Generates the embedded `const GEO = {...}` geodata blob used by the US map
# city picker in index.html.
#
# Inputs (place in the work directory, default = this script's directory):
#   countries50m.geojson   https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_admin_0_countries.geojson
#   timezones10m.geojson   https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_10m_time_zones.geojson
#   statelines50m.geojson  https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_admin_1_states_provinces_lines.geojson
#   states50m.geojson      https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_50m_admin_1_states_provinces.geojson
#
# Usage:
#   julia process_geo.jl [workdir]
#
# Output: <workdir>/geo.js — a single `const GEO={...};` statement with the
# lower-48 outline, Alaska outline, Hawaiian island rings, and the four
# continental time-zone polygons (UTC-5..-8), each clipped to the lower-48
# bounding box and Douglas-Peucker simplified. Paste it over the existing
# `const GEO={...};` line in index.html.
#
# Requires the JSON package (`import Pkg; Pkg.add("JSON")`).

using JSON

const SP = length(ARGS) >= 1 ? ARGS[1] : @__DIR__
const Pt = Tuple{Float64,Float64}

topts(ring) = Pt[(Float64(p[1]), Float64(p[2])) for p in ring]

function ringbbox(pts::Vector{Pt})
    x0, y0, x1, y1 = Inf, Inf, -Inf, -Inf
    for (x, y) in pts
        x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
    end
    (x0, y0, x1, y1)
end

"Douglas–Peucker simplification, tolerance in degrees"
function simplify(pts::Vector{Pt}, tol::Float64)
    n = length(pts)
    n < 3 && return pts
    keep = falses(n); keep[1] = true; keep[n] = true
    stack = [(1, n)]
    while !isempty(stack)
        (i0, i1) = pop!(stack)
        i1 - i0 < 2 && continue
        ax, ay = pts[i0]; bx, by = pts[i1]
        dx = bx - ax; dy = by - ay; len2 = dx * dx + dy * dy
        maxd = -1.0; maxi = 0
        for i in i0+1:i1-1
            px, py = pts[i]
            local qx, qy
            if len2 == 0.0
                qx, qy = ax, ay
            else
                t = clamp(((px - ax) * dx + (py - ay) * dy) / len2, 0.0, 1.0)
                qx = ax + t * dx; qy = ay + t * dy
            end
            d = hypot(px - qx, py - qy)
            if d > maxd
                maxd = d; maxi = i
            end
        end
        if maxd > tol
            keep[maxi] = true
            push!(stack, (i0, maxi)); push!(stack, (maxi, i1))
        end
    end
    pts[keep]
end

"Sutherland–Hodgman clip of a ring to an axis-aligned rectangle"
function cliprect(pts::Vector{Pt}, minx, miny, maxx, maxy)
    poly = pts
    for edge in 1:4
        isempty(poly) && break
        out = Pt[]
        inside(p) = edge == 1 ? p[1] >= minx :
                    edge == 2 ? p[1] <= maxx :
                    edge == 3 ? p[2] >= miny : p[2] <= maxy
        prev = poly[end]
        pin = inside(prev)
        for cur in poly
            cin = inside(cur)
            if cin != pin
                x1, y1 = prev; x2, y2 = cur
                if edge == 1
                    t = (minx - x1) / (x2 - x1); push!(out, (minx, y1 + t * (y2 - y1)))
                elseif edge == 2
                    t = (maxx - x1) / (x2 - x1); push!(out, (maxx, y1 + t * (y2 - y1)))
                elseif edge == 3
                    t = (miny - y1) / (y2 - y1); push!(out, (x1 + t * (x2 - x1), miny))
                else
                    t = (maxy - y1) / (y2 - y1); push!(out, (x1 + t * (x2 - x1), maxy))
                end
            end
            cin && push!(out, cur)
            prev = cur; pin = cin
        end
        poly = out
    end
    poly
end

"""
Insert points so no segment spans more than `maxd` degrees. Long straight
segments in lon/lat (the 49th-parallel border, meridian boundaries) must be
densified: projected parallels are arcs, and a single long chord can cut
several pixels into the neighboring country.
"""
function densify(pts::Vector{Pt}, maxd::Float64=1.0)
    out = Pt[pts[1]]
    for i in 2:length(pts)
        x1, y1 = pts[i-1]; x2, y2 = pts[i]
        n = ceil(Int, max(abs(x2 - x1), abs(y2 - y1)) / maxd)
        for k in 1:max(n, 1)
            t = k / max(n, 1)
            push!(out, (x1 + t * (x2 - x1), y1 + t * (y2 - y1)))
        end
    end
    out
end

function ringjs(pts::Vector{Pt})
    io = IOBuffer()
    print(io, "[")
    lastx = NaN; lasty = NaN; first = true
    for (x, y) in pts
        rx = round(x, digits=2); ry = round(y, digits=2)
        (rx == lastx && ry == lasty) && continue
        first || print(io, ",")
        print(io, "[", rx, ",", ry, "]")
        first = false; lastx = rx; lasty = ry
    end
    print(io, "]")
    String(take!(io))
end

function main()
    println("Parsing countries...")
    countries = JSON.parsefile(joinpath(SP, "countries50m.geojson"))
    usa = only(f for f in countries["features"] if f["properties"]["ADMIN"] == "United States of America")
    geom = usa["geometry"]
    polys = geom["type"] == "MultiPolygon" ? geom["coordinates"] : [geom["coordinates"]]

    lower48 = Pt[]; ak = Pt[]; hi = Vector{Pt}[]
    for poly in polys
        ring = topts(poly[1])
        (x0, y0, x1, y1) = ringbbox(ring)
        if x0 >= -125.5 && x1 <= -66 && y0 >= 24 && y1 <= 50
            length(ring) > length(lower48) && (lower48 = ring)
        elseif x1 < -125 && y0 > 50 && x0 > -180
            length(ring) > length(ak) && (ak = ring)
        elseif x0 >= -161.5 && x1 <= -154 && y0 >= 18 && y1 <= 23
            push!(hi, ring)
        end
    end
    println("raw: lower48 $(length(lower48)), AK $(length(ak)), HI rings $(length(hi))")

    l48s = densify(simplify(lower48, 0.04))
    aks = densify(simplify(ak, 0.09))
    # A coarser tolerance here folded Oahu's coastline into a
    # self-intersecting notch near Pearl Harbor that excluded Honolulu from
    # its own island polygon (point-in-polygon test used for the no-DST
    # region) - keep this tight enough to stay a simple (non-self-intersecting)
    # polygon around the real coastline.
    his = [simplify(r, 0.004) for r in hi]
    filter!(r -> length(r) >= 4, his)
    println("simplified: lower48 $(length(l48s)), AK $(length(aks)), HI rings $(length(his)) ($(sum(length, his)) pts)")

    println("Parsing time zones...")
    tz = JSON.parsefile(joinpath(SP, "timezones10m.geojson"))
    zones = Dict(z => String[] for z in 5:8)
    npts = 0
    for f in tz["features"]
        zv = get(f["properties"], "zone", nothing)
        zv === nothing && continue
        z = Float64(zv)
        zi = round(Int, z)
        (zi > -5 || zi < -8) && continue
        abs(z - zi) > 0.01 && continue
        geomf = f["geometry"]
        fpolys = geomf["type"] == "MultiPolygon" ? geomf["coordinates"] : [geomf["coordinates"]]
        for poly in fpolys, ring in poly
            pts = topts(ring)
            (x0, y0, x1, y1) = ringbbox(pts)
            (x1 < -126 || x0 > -66 || y1 < 23.5 || y0 > 50) && continue
            c = cliprect(pts, -126.0, 23.5, -66.0, 50.0)
            length(c) < 4 && continue
            s = densify(simplify(c, 0.04))
            length(s) < 4 && continue
            push!(zones[-zi], ringjs(s))
            npts += length(s)
        end
    end
    for z in 5:8
        println("zone -$z: $(length(zones[z])) rings")
    end
    println("zone points total: $npts")

    println("Parsing state boundary lines...")
    sl = JSON.parsefile(joinpath(SP, "statelines50m.geojson"))
    states = String[]
    spts = 0
    for f in sl["features"]
        adm0 = get(f["properties"], "ADM0_NAME", get(f["properties"], "adm0_name", ""))
        adm0 == "United States of America" || continue
        geomf = f["geometry"]
        lines = geomf["type"] == "MultiLineString" ? geomf["coordinates"] : [geomf["coordinates"]]
        for line in lines
            pts = topts(line)
            (x0, y0, x1, y1) = ringbbox(pts)
            (x1 < -126 || x0 > -66 || y1 < 23.5 || y0 > 50) && continue
            s = densify(simplify(pts, 0.05))
            length(s) < 2 && continue
            push!(states, ringjs(s))
            spts += length(s)
        end
    end
    println("state lines: $(length(states)) ($spts pts)")

    println("Extracting Arizona (opts out of DST)...")
    statepolys = JSON.parsefile(joinpath(SP, "states50m.geojson"))
    az = only(f for f in statepolys["features"] if get(f["properties"], "name", "") == "Arizona")
    azgeom = az["geometry"]
    azpolys = azgeom["type"] == "MultiPolygon" ? azgeom["coordinates"] : [azgeom["coordinates"]]
    azring = densify(simplify(topts(azpolys[1][1]), 0.01))
    println("AZ ring: $(length(azring)) pts")

    js = "const GEO={us48:" * ringjs(l48s) *
         ",az:" * ringjs(azring) *
         ",ak:" * ringjs(aks) *
         ",hi:[" * join((ringjs(r) for r in his), ",") * "]" *
         ",states:[" * join(states, ",") * "]" *
         ",zones:{m5:[" * join(zones[5], ",") * "],m6:[" * join(zones[6], ",") *
         "],m7:[" * join(zones[7], ",") * "],m8:[" * join(zones[8], ",") * "]}};"
    write(joinpath(SP, "geo.js"), js)
    println("geo.js bytes: $(filesize(joinpath(SP, "geo.js")))")
end

main()
