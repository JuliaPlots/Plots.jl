const _series_recipe_deps = Dict()

series_recipe_dependencies(st::Symbol, deps::Symbol...) = _series_recipe_deps[st] = deps  # COV_EXCL_LINE

seriestype_supported(st::Symbol) = seriestype_supported(backend(), st)

# returns :no, :native, or :recipe depending on how it's supported
function seriestype_supported(pkg::AbstractBackend, st::Symbol)
    # is it natively supported
    is_seriestype_supported(pkg, st) && return :native

    haskey(_series_recipe_deps, st) || return :no

    supported = true
    for dep in _series_recipe_deps[st]
        if seriestype_supported(pkg, dep) ≡ :no
            supported = false
            break
        end
    end
    return supported ? :recipe : :no
end

macro deps(st, args...)
    return :(PlotsBase.series_recipe_dependencies($(quot(st)), $(map(quot, args)...)))
end

# get a list of all seriestypes
function all_seriestypes()
    sts = Set{Symbol}(keys(_series_recipe_deps))
    for bsym in _initialized_backends
        be = backend_instance(bsym)
        sts = union(sts, Set{Symbol}(supported_seriestypes(be)))
    end
    return sts |> collect |> sort
end

# ----------------------------------------------------------------------------------
RecipesBase.apply_recipe(plotattributes::AKW, ::Type{T}, plt::AbstractPlot) where {T} =
    nothing

# ---------------------------------------------------------------------------

# for seriestype `line`, need to sort by x values

const POTENTIAL_VECTOR_ARGUMENTS = [
    :seriescolor,
    :seriesalpha,
    :linecolor,
    :linealpha,
    :linewidth,
    :linestyle,
    :line_z,
    :fillcolor,
    :fillalpha,
    :fill_z,
    :markercolor,
    :markeralpha,
    :markershape,
    :marker_z,
    :markerstrokecolor,
    :markerstrokealpha,
    :xerror,
    :yerror,
    :zerror,
    :series_annotations,
    :fillrange,
]

@nospecialize

@recipe function f(::Type{Val{:line}}, x, y, z)  # COV_EXCL_LINE
    indices = sortperm(x)
    x := x[indices]
    y := y[indices]

    # sort vector arguments
    for arg in POTENTIAL_VECTOR_ARGUMENTS
        if typeof(plotattributes[arg]) <: AVec
            plotattributes[arg] = _cycle(plotattributes[arg], indices)
        end
    end

    # a tuple as fillrange has to be handled differently
    if typeof(plotattributes[:fillrange]) <: Tuple
        lower, upper = plotattributes[:fillrange]
        typeof(lower) <: AVec && (lower = _cycle(lower, indices))
        typeof(upper) <: AVec && (upper = _cycle(upper, indices))
        plotattributes[:fillrange] = (lower, upper)
    end

    typeof(z) <: AVec && (z := z[indices])
    seriestype := :path
    ()
end
@deps line path

# a recipe that turns each of the `n` given points into several takes their per-point attributes along,
# `idx` being the given point of each new one; returns the attributes as they were given
function _spread_per_point!(plotattributes, n, idx)
    given = Dict{Symbol, Any}()
    for k in (:seriescolor, :linecolor, :linealpha, :linewidth, :linestyle, :line_z)
        v = get(plotattributes, k, nothing)
        v isa AVec && length(v) == n || continue
        given[k] = v
        plotattributes[k] = v[idx]
    end
    return given
end

# a scatter series that draws only its series annotations
_hide_markers!(plotattributes) = (plotattributes[:markersize] = plotattributes[:markerstrokewidth] = 0)

@recipe function f(::Type{Val{:hline}}, x, y, z)  # COV_EXCL_LINE
    n = length(y)
    _spread_per_point!(plotattributes, n, repeat(1:n, inner = 3))
    newx = repeat(Float64[1, 2, NaN], n)
    newy = vec(Float64[yi for i in 1:3, yi in y])
    x := newx
    y := newy
    seriestype := :straightline
    ()
end
@deps hline straightline

@recipe function f(::Type{Val{:vline}}, x, y, z)  # COV_EXCL_LINE
    n = length(y)
    _spread_per_point!(plotattributes, n, repeat(1:n, inner = 3))
    newx = vec(Float64[yi for i in 1:3, yi in y])
    x := newx
    y := repeat(Float64[1, 2, NaN], n)
    seriestype := :straightline
    ()
end
@deps vline straightline

@recipe function f(::Type{Val{:hspan}}, x, y, z)  # COV_EXCL_LINE
    n = div(length(y), 2)
    newx = repeat([-Inf, Inf, Inf, -Inf, NaN], outer = n)
    newy = vcat(map(i -> [y[2i - 1], y[2i - 1], y[2i], y[2i], NaN], 1:n)...)
    linewidth --> 0
    x := newx
    y := newy
    seriestype := :shape
    ()
end
@deps hspan shape

@recipe function f(::Type{Val{:vspan}}, x, y, z)  # COV_EXCL_LINE
    n = div(length(y), 2)
    newx = vcat(map(i -> [y[2i - 1], y[2i - 1], y[2i], y[2i], NaN], 1:n)...)
    newy = repeat([-Inf, Inf, Inf, -Inf, NaN], outer = n)
    linewidth --> 0
    x := newx
    y := newy
    seriestype := :shape
    ()
end
@deps vspan shape

# these draw at the positions they are given, so a lone number is a one element series
for st in (:hline, :vline, :hspan, :vspan)
    @eval RecipesPipeline.takes_positions(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end

# `[3, Inf]` spans everything above 3
for st in (:hspan, :vspan)
    @eval RecipesPipeline.keeps_infinite(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end

# these read their data from `y` but draw it against the x axis
for st in (:vline, :vspan, :histogram, :barhist, :stephist, :scatterhist)
    @eval RecipesPipeline.treats_y_as_x(::Type{Val{Symbol($(string(st)))}}) = true  # COV_EXCL_LINE
end

# ---------------------------------------------------------------------------
# path and scatter

# create a path from steps
@recipe function f(::Type{Val{:scatterpath}}, x, y, z)  # COV_EXCL_LINE
    x := x
    y := y
    seriestype := :scatter
    @series begin
        ()
    end
    @series begin
        seriestype := :path
        label := ""
        primary := false
        ()
    end
    primary := false
    ()
end
@deps scatterpath path scatter

# ---------------------------------------------------------------------------
# regression line and scatter

# plots line corresponding to linear regression of y on a constant and x
@recipe function f(::Type{Val{:linearfit}}, x, y, z)  # COV_EXCL_LINE
    x := x
    y := y
    seriestype := :scatter
    @series begin
        ()
    end
    @series begin
        y := mean(y) .+ cov(x, y) / var(x) .* (x .- mean(x))
        seriestype := :path
        label := ""
        primary := false
        ()
    end
    primary := false
    ()
end

@specialize

# ---------------------------------------------------------------------------
# steps

make_steps(x, st, even) = x
function make_steps(x::AbstractArray, st, even)
    n = length(x)
    n == 0 && return zeros(0)
    # categories step too, as strings
    newx = Vector{eltype(x) <: Number ? float(eltype(x)) : eltype(x)}(undef, 2n - (even ? 0 : 1))
    xstartindex = firstindex(x)
    newx[1] = x[xstartindex]
    for i in 2:n
        xindex = xstartindex - 1 + i
        idx = 2i - 1
        if st ≡ :mid
            newx[idx] = newx[idx - 1] = (x[xindex] + x[xindex - 1]) / 2
        else
            newx[idx] = x[xindex]
            newx[idx - 1] = x[st ≡ :pre ? xindex : xindex - 1]
        end
    end
    even && (newx[2n] = x[xstartindex - 1 + n])
    return newx
end
make_steps(t::Tuple, st, even) = Tuple(make_steps(ti, st, even) for ti in t)

step_points(st, x, y) =
    st ≡ :steppre ? (make_steps(x, :post, false), make_steps(y, :pre, false)) :
    st ≡ :stepmid ? (make_steps(x, :mid, true), make_steps(y, :post, true)) :
    (make_steps(x, :pre, false), make_steps(y, :post, false))

@nospecialize

# create a path from steps
@recipe function f(::Type{Val{:steppre}}, x, y, z)  # COV_EXCL_LINE
    plotattributes[:x], plotattributes[:y] = step_points(:steppre, x, y)
    given = _spread_per_point!(plotattributes, length(y), [(j + 1) ÷ 2 for j in eachindex(plotattributes[:y])])
    seriestype := :path

    # handle fillrange
    plotattributes[:fillrange] = make_steps(plotattributes[:fillrange], :pre, false)

    # the path comes first, so the secondary series for the markers takes its color,
    # it also takes the series annotations, which belong to the given points
    if plotattributes[:markershape] ≢ :none || plotattributes[:series_annotations] ≢ nothing
        @series begin
            legend_markershape := plotattributes[:markershape]
            markershape := :none
            series_annotations := nothing
            ()
        end
        plotattributes[:markershape] ≡ :none && _hide_markers!(plotattributes)
        seriestype := :scatter
        x := x
        y := y
        merge!(plotattributes, given)
        fillrange := nothing
        label := ""
        primary := false
    end
    ()
end
@deps steppre path scatter

# create a path from steps
@recipe function f(::Type{Val{:stepmid}}, x, y, z)  # COV_EXCL_LINE
    plotattributes[:x], plotattributes[:y] = step_points(:stepmid, x, y)
    given = _spread_per_point!(plotattributes, length(y), [(j + 1) ÷ 2 for j in eachindex(plotattributes[:y])])
    seriestype := :path

    # handle fillrange
    plotattributes[:fillrange] = make_steps(plotattributes[:fillrange], :post, true)

    # the path comes first, so the secondary series for the markers takes its color,
    # it also takes the series annotations, which belong to the given points
    if plotattributes[:markershape] ≢ :none || plotattributes[:series_annotations] ≢ nothing
        @series begin
            legend_markershape := plotattributes[:markershape]
            markershape := :none
            series_annotations := nothing
            ()
        end
        plotattributes[:markershape] ≡ :none && _hide_markers!(plotattributes)
        seriestype := :scatter
        x := x
        y := y
        merge!(plotattributes, given)
        fillrange := nothing
        label := ""
        primary := false
    end
    ()
end
@deps stepmid path scatter

# create a path from steps
@recipe function f(::Type{Val{:steppost}}, x, y, z)  # COV_EXCL_LINE
    plotattributes[:x], plotattributes[:y] = step_points(:steppost, x, y)
    given = _spread_per_point!(plotattributes, length(y), [(j + 1) ÷ 2 for j in eachindex(plotattributes[:y])])
    seriestype := :path

    # handle fillrange
    plotattributes[:fillrange] = make_steps(plotattributes[:fillrange], :post, false)

    # the path comes first, so the secondary series for the markers takes its color,
    # it also takes the series annotations, which belong to the given points
    if plotattributes[:markershape] ≢ :none || plotattributes[:series_annotations] ≢ nothing
        @series begin
            legend_markershape := plotattributes[:markershape]
            markershape := :none
            series_annotations := nothing
            ()
        end
        plotattributes[:markershape] ≡ :none && _hide_markers!(plotattributes)
        seriestype := :scatter
        x := x
        y := y
        merge!(plotattributes, given)
        fillrange := nothing
        label := ""
        primary := false
    end
    ()
end
@deps steppost path scatter

# ---------------------------------------------------------------------------
# contour3d

# the contour lines at the height of their level, for a backend without 3d contours
@recipe function f(::Type{Val{:contour3d}}, x, y, z)  # COV_EXCL_LINE
    xs, ys, zs = Float64[], Float64[], Float64[]
    # matrix `x` and `y` come wrapped like `z`, so all three are transposed alike
    x, y, zm = map(handle_surface, (x, y, z))
    # Contour.jl would take its levels from an extremum which is `NaN`
    (n = plotattributes[:levels]) isa Integer && (n = Contour.contourlevels(ignorenan_extrema(zm), n))
    for cl in Contour.levels(Contour.contours(x, y, zm, n))
        for line in Contour.lines(cl)
            lx, ly = Contour.coordinates(line)
            isempty(xs) || (push!(xs, NaN); push!(ys, NaN); push!(zs, NaN))
            append!(xs, lx)
            append!(ys, ly)
            append!(zs, fill(Contour.level(cl), length(lx)))
        end
    end
    x := xs
    y := ys
    z := zs
    line_z := zs
    # `line_z` replaces a single color by the default gradient, so make it a gradient of its own
    c = plotattributes[:linecolor]
    c in (:auto, :match) && (c = plotattributes[:seriescolor])
    color = get_series_color(c, plotattributes[:subplot], 1, :contour3d)
    color isa Colorant && (linecolor := _as_gradient(color))
    seriestype := :path3d
    ()
end
@deps contour3d path3d

# ---------------------------------------------------------------------------
# pixel

# one dot per point, a tiny circle where the backend has no pixel marker
@recipe function f(::Type{Val{:pixel}}, x, y, z)  # COV_EXCL_LINE
    seriestype := :scatter
    if is_marker_supported(:pixel)
        markershape := :pixel
    else
        markershape := :circle
        markersize --> 1
    end
    markerstrokewidth --> 0
    markerstrokealpha --> 0  # LaTeX draws a zero width as a hairline
    ()
end
@deps pixel scatter

# ---------------------------------------------------------------------------
# sticks

# create vertical line segments from fill
@recipe function f(::Type{Val{:sticks}}, x, y, z)  # COV_EXCL_LINE
    n = length(x)
    # categories become their positions on the axis, as for bar
    eltype(x) <: Number || (x = map(xi -> discrete_value!(plotattributes, :x, xi)[1], x))
    if (fr = plotattributes[:fillrange]) ≡ nothing
        sp = plotattributes[:subplot]
        fr = if sp[:yaxis][:scale] ≡ :identity
            0.0
        else
            NaNMath.min(axis_limits(sp, :y)[1], ignorenan_minimum(y))
        end
    end
    newx, newy, newz = zeros(3n), zeros(3n), z ≢ nothing ? zeros(3n) : nothing
    _stick_points!(newx, newy, newz, x, y, z, fr, n)
    x := newx
    y := newy
    if z ≢ nothing
        z := newz
    end
    fillrange := nothing
    seriestype := :path
    if (
            plotattributes[:linecolor] ≡ :auto &&
                plotattributes[:marker_z] ≢ nothing &&
                plotattributes[:line_z] ≡ nothing
        )
        line_z := plotattributes[:marker_z]
    end

    # create a primary series for the markers
    if plotattributes[:markershape] ≢ :none
        primary := false
        @series begin
            markershape := if plotattributes[:markershape] ≡ :arrow
                [isless(yi, 0.0) ? :downarrow : :uparrow for yi in y]
            else
                plotattributes[:markershape]
            end
            seriestype := :scatter
            x := x
            y := y
            if z ≢ nothing
                z := z
            end
            primary := true
            ()
        end
        markershape := :none
    elseif plotattributes[:series_annotations] ≢ nothing
        # the annotations belong to the tips
        @series begin
            _hide_markers!(plotattributes)
            seriestype := :scatter
            x := x
            y := y
            if z ≢ nothing
                z := z
            end
            primary := false
            ()
        end
    end
    series_annotations := nothing
    _spread_per_point!(plotattributes, n, repeat(1:n, inner = 3))
    ()
end
@deps sticks path scatter

@specialize

# ---------------------------------------------------------------------------
# loops of the series recipes below, outside `@nospecialize` to be compiled for the types of the data

# three points per stick: its foot, its tip and a `NaN`
function _stick_points!(newx, newy, newz, x, y, z, fr, n)
    for (i, (xi, yi, zi)) in enumerate(zip(x, y, z ≢ nothing ? z : 1:n))
        j = 3i - 2
        newx[j] = newx[j + 1] = xi
        newx[j + 2] = newy[j + 2] = NaN
        if z ≢ nothing
            newy[j] = newy[j + 1] = yi
            newz[j], newz[j + 1], newz[j + 2] = _cycle(fr, i), zi, NaN
        else
            newy[j], newy[j + 1] = _cycle(fr, i), yi
        end
    end
    return
end

# a closed rectangle per bar
function _bar_points!(xseg, yseg, procx, procy, hw, fillto, n)
    for i in 1:n
        yi = procy[i]
        center = procx[i]
        isfinite(center) && isfinite(yi) || continue
        hwi = _cycle(hw, i)
        fi = _cycle(fillto, i)
        push!(xseg, center - hwi, center - hwi, center + hwi, center + hwi, center - hwi)
        push!(yseg, yi, fi, fi, yi, yi)
    end
    return
end

# a rectangle of five points and a `NaN` per cell
function _heatmap_cells!(x_pts, y_pts, fz, xe, ye, z)
    m, n = size(z)
    for i in 1:m, j in 1:n  # i ≡ y, j ≡ x
        k = (j - 1) * m + i
        p = 6(k - 1)
        x_pts[p + 1] = x_pts[p + 4] = x_pts[p + 5] = xe[j]
        x_pts[p + 2] = x_pts[p + 3] = xe[j + 1]
        y_pts[p + 1] = y_pts[p + 2] = y_pts[p + 5] = ye[i]
        y_pts[p + 3] = y_pts[p + 4] = ye[i + 1]
        fz[k] = z[i, j]
    end
    return
end

# ---------------------------------------------------------------------------
# bezier curves

# get the value of the curve point at position t, with de Casteljau's algorithm: exact for constant points
function bezier_value(pts::AVec, t::Real)
    vals = float.(pts)
    for n in (length(vals) - 1):-1:1, i in 1:n
        vals[i] += t * (vals[i + 1] - vals[i])
    end
    return first(vals)
end

@nospecialize

# create segmented bezier curves in place of line segments
@recipe function f(::Type{Val{:curves}}, x, y, z; npoints = 30)  # COV_EXCL_LINE
    args = z ≢ nothing ? (x, y, z) : (x, y)
    newx, newy = zeros(0), zeros(0)
    newfr = (fr = plotattributes[:fillrange]) ≢ nothing ? zeros(0) : nothing
    newz = z ≢ nothing ? zeros(0) : nothing
    # a `line_z` with one value per control point is interpolated as the coordinates are
    lz = get(plotattributes, :line_z, nothing)
    newlz = lz isa AVec && length(lz) == length(x) ? zeros(0) : nothing

    # for each line segment (point series with no NaNs), convert it into a bezier curve
    # where the points are the control points of the curve
    for rng in DataSeries.iter_segments(args...)
        length(rng) < 2 && continue
        ts = range(0, stop = 1, length = npoints)
        nanappend!(newx, map(t -> bezier_value(_cycle(x, rng), t), ts))
        nanappend!(newy, map(t -> bezier_value(_cycle(y, rng), t), ts))
        if z ≢ nothing
            nanappend!(newz, map(t -> bezier_value(_cycle(z, rng), t), ts))
        end
        if fr ≢ nothing
            nanappend!(newfr, map(t -> bezier_value(_cycle(fr, rng), t), ts))
        end
        if newlz ≢ nothing
            nanappend!(newlz, map(t -> bezier_value(_cycle(lz, rng), t), ts))
        end
    end

    x := newx
    y := newy
    if z ≡ nothing
        seriestype := :path
    else
        seriestype := :path3d
        z := newz
    end
    if fr ≢ nothing
        fillrange := newfr
    end
    if newlz ≢ nothing
        line_z := newlz
    end
    ()
end
@deps curves path

# ---------------------------------------------------------------------------

_permuted(letter, perm) =
    perm ≡ :none ? letter : letter ≡ perm[1] ? perm[2] : letter ≡ perm[2] ? perm[1] : letter
_scale(plotattributes, letter) = get(
    plotattributes,
    get_attr_symbol(_permuted(letter, get(plotattributes, :permute, :none)), :scale),
    :identity,
)

# create a bar plot as a filled step function
@recipe function f(::Type{Val{:bar}}, x, y, z)  # COV_EXCL_LINE
    if typeof(y) <: NamedTuple
        names = collect(keys(y))
        values_y = [values(y)...]
        plotnames = string.(names)

        x = plotnames
        y = values_y
    end
    # `permute` swaps x and y after this recipe, so the axes set up here swap with them
    perm = get(plotattributes, :permute, :none)
    get_attr_symbol(_permuted(:y, perm), :limits_modifiers) --> :none
    procx, procy, xscale, yscale, _ = _preprocess_barlike(plotattributes, x, y)
    nx, ny = length(procx), length(procy)
    axis = plotattributes[:subplot][get_attr_symbol(_permuted(:x, perm), :axis)]
    cv = map(xi -> discrete_value!(plotattributes, :x, xi)[1], procx)
    procx = if nx == ny
        cv
    elseif nx == ny + 1
        0.5diff(cv) + @view(cv[1:(end - 1)])
    else
        error(
            "bar recipe: x must be same length as y (centers), or one more than y (edges).\n\t\tlength(x)=$(length(x)), length(y)=$(length(y))",
        )
    end

    # compute half-width of bars
    bw = plotattributes[:bar_width]
    hw = if bw ≡ nothing
        0.5Commons._bar_width * if nx > 1
            ignorenan_minimum(filter(>(0), diff(sort(procx))))
        else
            1
        end
    else
        map(i -> 0.5_cycle(bw, i), eachindex(procx))
    end

    # make fillto a vector... default fills to 0
    if (fillto = plotattributes[:fillrange]) ≡ nothing
        fillto = 0
    end
    if yscale in _log_scales && !all(_is_positive, fillto)
        # github.com/JuliaPlots/Plots.jl/issues/4502
        # https://github.com/JuliaPlots/Plots.jl/issues/4774
        T = float(eltype(y))
        min_y = NaNMath.minimum(_positive_else_nan.(T, y))
        base = _log_scale_bases[yscale]
        baseline = floor_base(min_y, base)
        if min_y == baseline
            baseline /= base
        end
        # the bars reach down to a lower limit that is given
        lims = plotattributes[:subplot][get_attr_symbol(_permuted(:y, perm), :axis)][:lims]
        lims isa Tuple && (lo = first(lims)) isa Real && _is_positive(lo) && (baseline = min(baseline, lo))
        fillto = map(x -> _is_positive(x) ? T(x) : T(baseline), fillto)
    end

    xseg, yseg = map(_ -> Segments(), 1:2)
    _bar_points!(xseg, yseg, procx, procy, hw, fillto, ny)

    # widen limits out a bit
    expand_extrema!(
        axis,
        Axes.scale_lims(ignorenan_extrema(xseg.pts)..., Axes.default_widen_factor, xscale),
    )

    # draw the bar shapes
    @series begin
        seriestype := :shape
        series_annotations := nothing
        primary := true
        # a bar without a position or height is left out, and its color with it
        drawn = findall(i -> isfinite(procx[i]) && isfinite(procy[i]), 1:ny)
        if length(drawn) < ny
            for attr in (_segmenting_vector_attributes..., :line_z, :fill_z)
                v = plotattributes[attr]
                v isa AVec && (plotattributes[attr] = _cycle(v, drawn))
            end
        end
        x := xseg.pts
        y := yseg.pts
        ()
    end

    # add empty series
    primary := false
    seriestype := :scatter
    markersize := 0
    markeralpha := 0
    fillrange := nothing
    x := procx
    y := procy
    ()
end
@deps bar shape

# ---------------------------------------------------------------------------
# PlotsBase Heatmap
@recipe function f(::Type{Val{:plots_heatmap}}, x, y, z)  # COV_EXCL_LINE
    xe, ye = heatmap_edges(x), heatmap_edges(y)
    m, n = size(z.surf)
    x_pts, y_pts = fill(NaN, 6m * n), fill(NaN, 6m * n)
    fz = zeros(m * n)
    _heatmap_cells!(x_pts, y_pts, fz, xe, ye, z.surf)
    fill_z := fz
    line_z := fz
    x := x_pts
    y := y_pts
    z := nothing
    seriestype := :shape
    label := ""
    limits_modifiers --> :none
    ()
end
@deps plots_heatmap shape

# the hexagons of matplotlib's `hexbin`: a lattice of centers and another one shifted by half a bin,
# each observation going to the nearest center
@recipe function f(::Type{Val{:hexbin}}, x, y, z)  # COV_EXCL_LINE
    xscale, yscale = _scale(plotattributes, :x), _scale(plotattributes, :y)
    (fx, fy), (gx, gy) = RecipesPipeline.scale_func.((xscale, yscale)), RecipesPipeline.inverse_scale_func.((xscale, yscale))
    bins, wts = plotattributes[:bins], plotattributes[:weights]
    nx = bins isa Tuple ? first(bins) : bins ≡ :auto ? 100 : bins
    ny = bins isa Tuple ? last(bins) : floor(Int, nx / √3)
    inds = filter(i -> isfinite(fx(x[i])) && isfinite(fy(y[i])), eachindex(x, y))
    u, v = fx.(x[inds]), fy.(y[inds])
    (x0, x1), (y0, y1) = isempty(u) ? ((0.0, 1.0), (0.0, 1.0)) : (extrema(u), extrema(v))
    x0 == x1 && ((x0, x1) = (x0 - 0.5, x1 + 0.5))
    y0 == y1 && ((y0, y1) = (y0 - 0.5, y1 + 0.5))
    x0, x1 = x0 - 1.0e-9(x1 - x0), x1 + 1.0e-9(x1 - x0)
    dx, dy = (x1 - x0) / nx, (y1 - y0) / ny
    c1, c2 = zeros(nx + 1, ny + 1), zeros(nx, ny)
    for (k, i) in enumerate(inds)
        p, q = (u[k] - x0) / dx, (v[k] - y0) / dy
        p1, q1, p2, q2 = round(Int, p), round(Int, q), floor(Int, p), floor(Int, q)
        w = wts ≡ nothing ? 1 : wts[i]
        if (p - p1)^2 + 3(q - q1)^2 < (p - p2 - 0.5)^2 + 3(q - q2 - 0.5)^2
            c1[p1 + 1, q1 + 1] += w
        else
            c2[p2 + 1, q2 + 1] += w
        end
    end
    hx, hy = dx * [0.5, 0.5, 0, -0.5, -0.5, 0, 0.5], dy / 3 * [-0.5, 0.5, 1, 0.5, -0.5, -1, -0.5]
    xs, ys, fz = Float64[], Float64[], Float64[]
    for (c, o) in ((c1, 0), (c2, 0.5)), I in CartesianIndices(c)
        iszero(c[I]) && !plotattributes[:show_empty_bins] && continue
        push!(append!(xs, gx.(x0 + (I[1] - 1 + o) * dx .+ hx)), NaN)
        push!(append!(ys, gy.(y0 + (I[2] - 1 + o) * dy .+ hy)), NaN)
        push!(fz, c[I])
    end
    fill_z := fz
    line_z := fz
    x := xs
    y := ys
    z := nothing
    seriestype := :shape
    label := ""
    ()
end
@deps hexbin shape

@specialize

RecipesPipeline.is3d(::Type{Val{:plots_heatmap}}) = true  # COV_EXCL_LINE
RecipesPipeline.is_surface(::Type{Val{:plots_heatmap}}) = true  # COV_EXCL_LINE
RecipesPipeline.is_surface(::Type{Val{:hexbin}}) = true  # COV_EXCL_LINE
# so that a matrix from a user recipe with `seriestype := :spy` is wrapped in a Surface
RecipesPipeline.is_surface(::Type{Val{:spy}}) = true  # COV_EXCL_LINE
# ---------------------------------------------------------------------------
# Histograms

_bin_centers(v::AVec) = (@view(v[1:(end - 1)]) + @view(v[2:end])) / 2
_bin_centers(v::AVec, scale::Symbol) =
if scale in _log_scales
    RecipesPipeline.inverse_scale_func(scale).(_bin_centers(RecipesPipeline.scale_func(scale).(v)))
else
    _bin_centers(v)
end

_is_positive(x) = (x > 0) && !(x ≈ 0)

_positive_else_nan(::Type{T}, x::Real) where {T} = _is_positive(x) ? T(x) : T(NaN)

_scale_adjusted_values(
    ::Type{T},
    V::AbstractArray,
    scale::Symbol,
) where {T <: AbstractFloat} = scale in _log_scales ? _positive_else_nan.(T, V) : T.(V)

_binbarlike_baseline(min_value::T, scale::Symbol) where {T <: Real} =
if scale in _log_scales
    isnan(min_value) ? T(1.0e-3) : floor_base(min_value, _log_scale_bases[scale])
else
    zero(T)
end

function _preprocess_binbarlike_weights(
        ::Type{T},
        w,
        wscale::Symbol,
    ) where {T <: AbstractFloat}
    w_adj = _scale_adjusted_values(T, w, wscale)
    w_min = ignorenan_minimum(w_adj)
    w_max = ignorenan_maximum(w_adj)
    baseline = _binbarlike_baseline(w_min, wscale)
    return w_adj, baseline
end

function _preprocess_barlike(plotattributes, x, y)
    xscale, yscale = _scale(plotattributes, :x), _scale(plotattributes, :y)
    weights, baseline = _preprocess_binbarlike_weights(float(eltype(y)), y, yscale)
    return x, weights, xscale, yscale, baseline
end

function _preprocess_binlike(plotattributes, x, y)
    xscale, yscale = _scale(plotattributes, :x), _scale(plotattributes, :y)
    T = float(promote_type(eltype(x), eltype(y)))
    edge = T.(x)
    weights, baseline = _preprocess_binbarlike_weights(T, y, yscale)
    return edge, weights, xscale, yscale, baseline
end

@nospecialize

@recipe function f(::Type{Val{:barbins}}, x, y, z)  # COV_EXCL_LINE
    edge, weights, xscale, yscale, baseline = _preprocess_binlike(plotattributes, x, y)
    if plotattributes[:bar_width] ≡ nothing
        bar_width := diff(edge)
    end
    x := _bin_centers(edge)
    y := weights
    seriestype := :bar
    ()
end
@deps barbins bar

@recipe function f(::Type{Val{:scatterbins}}, x, y, z)  # COV_EXCL_LINE
    edge, weights, xscale, yscale, baseline = _preprocess_binlike(plotattributes, x, y)
    @series begin
        x := _bin_centers(edge)
        xerror := diff(edge) / 2
        primary := false
        seriestype := :xerror
        ()
    end
    x := _bin_centers(edge)
    y := weights
    seriestype := :scatter
    ()
end
@deps scatterbins xerror scatter

@specialize

function _stepbins_path(edge, weights, baseline::Real, xscale::Symbol, yscale::Symbol)
    log_scale_x = xscale in _log_scales
    log_scale_y = yscale in _log_scales

    nbins = length(eachindex(weights))
    if length(eachindex(edge)) != nbins + 1
        error("Edge vector must be 1 longer than weight vector")
    end

    x = eltype(edge)[]
    y = eltype(weights)[]

    it_tuple_e = iterate(edge)
    a, it_state_e = it_tuple_e
    it_tuple_e = iterate(edge, it_state_e)
    it_tuple_w = iterate(weights)

    last_w = eltype(weights)(NaN)

    while it_tuple_e ≢ nothing && it_tuple_w ≢ nothing
        b, it_state_e = it_tuple_e
        w, it_state_w = it_tuple_w

        if log_scale_x && a ≈ 0
            a = oftype(a, b / _log_scale_bases[xscale]^3)
        end

        if isnan(w)
            if !isnan(last_w)
                push!(x, a, NaN)
                push!(y, baseline, NaN)
            end
        else
            if isnan(last_w)
                push!(x, a)
                push!(y, baseline)
            end
            push!(x, a, b)
            push!(y, w, w)
        end

        a = oftype(a, b)
        last_w = oftype(last_w, w)

        it_tuple_e = iterate(edge, it_state_e)
        it_tuple_w = iterate(weights, it_state_w)
    end
    if (last_w != baseline)
        push!(x, a)
        push!(y, baseline)
    end

    return (x, y)
end

@recipe function f(::Type{Val{:stepbins}}, x, y, z)  # COV_EXCL_LINE
    @nospecialize

    edge, weights, xscale, yscale, baseline = _preprocess_binlike(plotattributes, x, y)

    xpts, ypts = _stepbins_path(edge, weights, baseline, xscale, yscale)

    # create a secondary series for the markers
    if plotattributes[:markershape] ≢ :none
        @series begin
            seriestype := :scatter
            x := _bin_centers(edge)
            y := weights
            fillrange := nothing
            label := ""
            primary := false
            ()
        end
        markershape := :none
        xerror := :none
        yerror := :none
    end

    x := xpts
    y := ypts
    seriestype := :path
    ()
end
@deps stepbins path

function wand_edges(x...)
    @maxlog_warn """"
    Load the StatsPlots package in order to use :wand bins.
    Defaulting to :auto
    """ once = true
    return :auto
end

function _auto_binning_nbins(
        vs::NTuple{N, AbstractVector},
        dim::Integer;
        mode::Symbol = :auto,
    ) where {N}
    max_bins = 10_000
    _cl(x) = min(ceil(Int, max(x, one(x))), max_bins)
    _iqr(v) = (
        q = Statistics.quantile(v, 0.75) - Statistics.quantile(v, 0.25);
        q > 0 ? q : oftype(q, 1)
    )
    _span(v) = maximum(v) - minimum(v)

    n_samples = length(LinearIndices(first(vs)))

    # The nd estimator is the key to most automatic binning methods, and is modified for twodimensional histograms to include correlation
    nd = n_samples^(1 / (2 + N))
    nd = if N == 2  # a constant variable has no correlation, but `NaN`
        NaNMath.min(n_samples^(1 / (2 + N)), nd / (1 - cor(first(vs), last(vs))^2)^(3 // 8))
    else # the >2-dimensional case does not have a nice solution to correlations
        nd
    end

    v = vs[dim]
    mode ≡ :auto && (mode = :fd)

    return if mode ≡ :sqrt  # Square-root choice
        _cl(sqrt(n_samples))
    elseif mode ≡ :sturges  # Sturges' formula
        _cl(log2(n_samples) + 1)
    elseif mode ≡ :rice  # Rice Rule
        _cl(2 * nd)
    elseif mode ≡ :scott  # Scott's normal reference rule
        _cl(_span(v) / (3.5 * Statistics.std(v) / nd))
    elseif mode ≡ :fd  # Freedman–Diaconis rule
        _cl(_span(v) / (2 * _iqr(v) / nd))
    elseif mode ≡ :wand
        wand_edges(v)  # this makes this function not type stable, but the type instability does not propagate
    else
        error("Unknown auto-binning mode $mode")
    end
end

# with no data, a single empty bin
_hist_edge(vs::NTuple{N, AbstractVector}, dim::Integer, binning::Integer) where {N} =
    isempty(vs[dim]) ? (0.0:1.0) : StatsBase.histrange(vs[dim], binning, :left)
_hist_edge(vs::NTuple{N, AbstractVector}, dim::Integer, binning::Symbol) where {N} =
    _hist_edge(vs, dim, isempty(vs[dim]) ? 1 : _auto_binning_nbins(vs, dim, mode = binning))
_hist_edge(vs::NTuple{N, AbstractVector}, dim::Integer, binning::AbstractVector) where {N} =
    binning

_hist_edges(vs::NTuple{N, AbstractVector}, binning::NTuple{N, Any}) where {N} =
    map(dim -> _hist_edge(vs, dim, binning[dim]), Tuple(1:N))

_hist_edges(
    vs::NTuple{N, AbstractVector},
    binning::Union{Integer, Symbol, AbstractVector},
) where {N} = map(dim -> _hist_edge(vs, dim, binning), Tuple(1:N))

_hist_norm_mode(mode::Symbol) = mode
_hist_norm_mode(mode::Bool) = mode ? :pdf : :none

_scaled_binning(binning::AbstractVector, f) = f.(binning)
_scaled_binning(binning, f) = binning

function _make_hist(
        vs::NTuple{N, AbstractVector},
        binning;
        normed = false,
        weights = nothing,
        scales = ntuple(_ -> :identity, N),
    ) where {N}
    # on a log axis the bins are spaced evenly in the log, and values it cannot show are dropped like NaNs
    fs = map(s -> s in _log_scales ? RecipesPipeline.scale_func(s) : identity, scales)
    tvs = map((f, v) -> f.(v), fs, vs)
    keep = reduce((a, b) -> a .& b, map(v -> isfinite.(v), tvs))
    localvs = map(v -> v[keep], tvs)
    binning = map(_scaled_binning, binning isa Tuple ? binning : map(_ -> binning, fs), fs)
    edges = _hist_edges(localvs, binning)
    h = float(
        weights ≡ nothing ?
            StatsBase.fit(StatsBase.Histogram, localvs, edges, closed = :left) :
            StatsBase.fit(
                StatsBase.Histogram,
                localvs,
                StatsBase.Weights(weights[keep]),
                edges,
                closed = :left,
            ),
    )
    if any(s -> s in _log_scales, scales)
        invs = map(s -> s in _log_scales ? RecipesPipeline.inverse_scale_func(s) : identity, scales)
        h = StatsBase.Histogram(map((f, e) -> f.(e), invs, h.edges), h.weights, h.closed, h.isdensity)
    end
    mode = _hist_norm_mode(normed)
    N == 2 && mode in (:x, :y) && return _normalize_slices!(h, mode)
    return LinearAlgebra.normalize!(h; mode)
end

# `:y` makes the weights along y sum to one, for each bin of x, and `:x` the other way round
function _normalize_slices!(h, mode)
    totals = sum(h.weights, dims = mode ≡ :y ? 2 : 1)
    h.weights ./= ifelse.(iszero.(totals), one(eltype(totals)), totals)
    return h
end

@nospecialize

_series_hist(plotattributes, y) = _make_hist(
    tuple(y),
    plotattributes[:bins],
    normed = plotattributes[:normalize],
    weights = plotattributes[:weights],
    scales = (_scale(plotattributes, :x),),
)

@recipe function f(::Type{Val{:histogram}}, x, y, z)  # COV_EXCL_LINE
    h = _series_hist(plotattributes, y)
    x := h.edges[1]
    y := h.weights
    seriestype := length(h.weights) > 400 ? :stepbins : :barbins  # too many bars to tell apart
    ()
end
@deps histogram barbins

@recipe function f(::Type{Val{:barhist}}, x, y, z)  # COV_EXCL_LINE
    h = _series_hist(plotattributes, y)
    x := h.edges[1]
    y := h.weights
    seriestype := :barbins
    ()
end
@deps barhist barbins

@recipe function f(::Type{Val{:stephist}}, x, y, z)  # COV_EXCL_LINE
    h = _series_hist(plotattributes, y)
    x := h.edges[1]
    y := h.weights
    seriestype := :stepbins
    ()
end
@deps stephist stepbins

@recipe function f(::Type{Val{:scatterhist}}, x, y, z)  # COV_EXCL_LINE
    h = _make_hist(
        tuple(y),
        plotattributes[:bins],
        normed = plotattributes[:normalize],
        weights = plotattributes[:weights],
        scales = (_scale(plotattributes, :x),),
    )
    x := h.edges[1]
    y := h.weights
    seriestype := :scatterbins
    ()
end
@deps scatterhist scatterbins

@recipe function f(h::StatsBase.Histogram{T, 1, E}) where {T, E}  # COV_EXCL_LINE
    seriestype --> :barbins

    st_map = Dict(
        :bar => :barbins,
        :scatter => :scatterbins,
        :step => :stepbins,
        :steppost => :stepbins, # :step can be mapped to :steppost in pre-processing
    )
    seriestype := get(st_map, plotattributes[:seriestype], plotattributes[:seriestype])

    if plotattributes[:seriestype] ≡ :scatterbins
        # Workaround, error bars currently not set correctly by scatterbins
        edge, weights, xscale, yscale, baseline =
            _preprocess_binlike(plotattributes, h.edges[1], h.weights)
        xerror --> diff(h.edges[1]) / 2
        seriestype := :scatter
        (PlotsBase._bin_centers(edge), weights)
    else
        (h.edges[1], h.weights)
    end
end

@recipe f(hv::AbstractVector{H}) where {H <: StatsBase.Histogram} =  # COV_EXCL_LINE
    for h in hv
    @series begin
        h
    end
end

# ---------------------------------------------------------------------------
# Histogram 2D

@recipe function f(::Type{Val{:bins2d}}, x, y, z)  # COV_EXCL_LINE
    edge_x, edge_y, weights = x, y, z.surf

    float_weights = float(weights)
    if !plotattributes[:show_empty_bins]
        if float_weights ≡ weights
            float_weights = deepcopy(float_weights)
        end
        for (i, c) in enumerate(float_weights)
            c == 0 && (float_weights[i] = NaN)
        end
    end

    x := edge_x
    y := edge_y
    z := Surface(permutedims(float_weights))
    seriestype := :heatmap
    ()
end
PlotsBase.@deps bins2d heatmap

@recipe function f(::Type{Val{:histogram2d}}, x, y, z)  # COV_EXCL_LINE
    h = _make_hist(
        (x, y),
        plotattributes[:bins],
        normed = plotattributes[:normalize],
        weights = plotattributes[:weights],
        scales = (_scale(plotattributes, :x), _scale(plotattributes, :y)),
    )
    x := h.edges[1]
    y := h.edges[2]
    z := Surface(h.weights)
    seriestype := :bins2d
    ()
end
@deps histogram2d bins2d

# a box for each bin of a two dimensional histogram, its top and four sides
@recipe function f(::Type{Val{:histogram3d}}, x, y, z)  # COV_EXCL_LINE
    h = _make_hist(
        (x, y),
        plotattributes[:bins],
        normed = plotattributes[:normalize],
        weights = plotattributes[:weights],
        scales = (_scale(plotattributes, :x), _scale(plotattributes, :y)),
    )
    (ex, ey), T = h.edges, float(eltype(h.weights))
    w, baseline = _preprocess_binbarlike_weights(T, h.weights, _scale(plotattributes, :z))
    # each box is a mesh of its own, drawn from the back: a mesh sorts its faces by their
    # middles, which brings the sides of a tall box in front of a low box before it
    sp = plotattributes[:subplot]
    fx, fy = RecipesPipeline.scale_func.((_scale(plotattributes, :x), _scale(plotattributes, :y)))
    az = first(sp[:camera])
    ax = sind(az) * (sp[:xaxis][:flip] ? -1 : 1) / (fx(last(ex)) - fx(first(ex)))
    ay = -cosd(az) * (sp[:yaxis][:flip] ? -1 : 1) / (fy(last(ey)) - fy(first(ey)))
    nearness((i, j)) = ax * (fx(ex[i]) + fx(ex[i + 1])) + ay * (fy(ey[j]) + fy(ey[j + 1]))
    bins = sort!([(i, j) for j in axes(w, 2) for i in axes(w, 1) if w[i, j] > baseline], by = nearness)
    # a gradient colors the boxes by their height
    c = plotattributes[:fillcolor] ≡ :match ? plotattributes[:seriescolor] : plotattributes[:fillcolor]
    by_height = get_series_color(c, sp, 1, :mesh3d) isa ColorGradient
    for (n, (i, j)) in enumerate(bins)
        cx = (ex[i], ex[i + 1], ex[i + 1], ex[i], ex[i], ex[i + 1], ex[i + 1], ex[i])
        cy = (ey[j], ey[j], ey[j + 1], ey[j + 1], ey[j], ey[j], ey[j + 1], ey[j + 1])
        cz = (baseline, baseline, baseline, baseline, w[i, j], w[i, j], w[i, j], w[i, j])
        # corners of their own, so each face stays flat where the backend smooths shared ones
        faces = ((5, 6, 7, 8), (1, 2, 6, 5), (2, 3, 7, 6), (3, 4, 8, 7), (4, 1, 5, 8))
        @series begin
            # a vector gives each bin a value of its own, running along x first
            for attr in _segmenting_vector_attributes
                v = plotattributes[attr]
                v isa AVec && (plotattributes[attr] = _cycle(v, LinearIndices(w)[i, j]))
            end
            primary := n == 1
            x := [cx[k] for f in faces for k in f]
            y := [cy[k] for f in faces for k in f]
            z := [cz[k] for f in faces for k in f]
            connections := [4(m - 1) .+ (1, 2, 3, 4) for m in eachindex(faces)]
            by_height && (fill_z := fill(w[i, j], length(faces)))
            linecolor --> :black
            seriestype := :mesh3d
            ()
        end
    end
end
@deps histogram3d mesh3d

@recipe function f(h::StatsBase.Histogram{T, 2, E}) where {T, E}  # COV_EXCL_LINE
    seriestype --> :bins2d
    (h.edges[1], h.edges[2], Surface(h.weights))
end

# ---------------------------------------------------------------------------
# pie
@recipe function f(::Type{Val{:pie}}, x, y, z)  # COV_EXCL_LINE
    framestyle --> :none
    aspect_ratio --> 1
    y = map(v -> isfinite(v) ? v : zero(v), y)  # a slice without a value
    s = sum(y)
    θ = 0
    colors = plotattributes[:seriescolor]
    for i in eachindex(y)
        θ_new = iszero(s) ? θ : θ + 2π * y[i] / s
        coords = [(0.0, 0.0); partialcircle(θ, θ_new, 50)]
        @series begin
            seriescolor := _cycle(colors, i)
            seriestype := :shape
            label --> string(x[i])
            x := first.(coords)
            y := last.(coords)
        end
        θ = θ_new
    end
end
@deps pie shape

# ---------------------------------------------------------------------------
# mesh 3d replacement for non-plotly backends

@recipe function f(::Type{Val{:mesh3d}}, x, y, z)  # COV_EXCL_LINE
    # As long as no i,j,k are supplied this should work with PyPlot and GR
    seriestype := :surface
    if plotattributes[:connections] ≢ nothing
        "Giving triangles using the connections argument is only supported on Plotly backend." |>
            ArgumentError |>
            throw
    end
    ()
end

# ---------------------------------------------------------------------------
# shape 3d: each polygon is filled as a mesh of triangles and outlined

RecipesPipeline.is3d(::Type{Val{:shape3d}}) = true  # COV_EXCL_LINE
RecipesPipeline.needs_3d_axes(::Type{Val{:shape3d}}) = true  # COV_EXCL_LINE

# ear clipping, in the plane of the polygon seen along the axis its normal is closest to
function polygon_triangles(x, y, z)
    n = length(x)
    n > 1 && (x[1], y[1], z[1]) == (x[n], y[n], z[n]) && (n -= 1)
    normal = (0.0, 0.0, 0.0)
    for i in 1:n
        j = mod1(i + 1, n)
        normal = normal .+ ((y[i] - y[j]) * (z[i] + z[j]), (z[i] - z[j]) * (x[i] + x[j]), (x[i] - x[j]) * (y[i] + y[j]))
    end
    u, v = deleteat!(Any[x, y, z], argmax(abs.(normal)))
    cross(a, b, c) = (u[b] - u[a]) * (v[c] - v[a]) - (v[b] - v[a]) * (u[c] - u[a])
    s = sign(sum(i -> cross(1, i, i + 1), 2:(n - 1); init = 0.0))
    idx, tris = collect(1:n), NTuple{3, Int}[]
    while length(idx) > 3
        m = length(idx)
        ear = findfirst(1:m) do k
            a, b, c = idx[mod1(k - 1, m)], idx[k], idx[mod1(k + 1, m)]
            s * cross(a, b, c) > 0 && !any(idx) do p
                p ∉ (a, b, c) && s * cross(a, b, p) ≥ 0 && s * cross(b, c, p) ≥ 0 && s * cross(c, a, p) ≥ 0
            end
        end
        ear ≡ nothing && break
        push!(tris, (idx[mod1(ear - 1, m)], idx[ear], idx[mod1(ear + 1, m)]))
        deleteat!(idx, ear)
    end
    length(idx) == 3 && push!(tris, Tuple(idx))
    return tris
end

@recipe function f(::Type{Val{:shape3d}}, x, y, z)  # COV_EXCL_LINE
    tris = [map(t -> t .+ (first(r) - 1), polygon_triangles(x[r], y[r], z[r])) for r in DataSeries.iter_segments(x, y, z)]
    connections = reduce(vcat, tris; init = NTuple{3, Int}[])
    if isempty(connections)
        seriestype := :path3d
        x, y, z
    else
        @series begin
            seriestype := :path3d
            primary := false
            x, y, z
        end
        # a vector gives each polygon a value, as for a shape in 2d, which its triangles share
        for attr in (_segmenting_vector_attributes..., :fill_z)
            (v = get(plotattributes, attr, nothing)) isa AVec || continue
            plotattributes[attr] = [_cycle(v, k) for (k, t) in enumerate(tris) for _ in t]
        end
        seriestype := :mesh3d
        connections := connections
        linewidth := 0
        ()
    end
end

# ---------------------------------------------------------------------------
# scatter 3d

@recipe function f(::Type{Val{:scatter3d}}, x, y, z)  # COV_EXCL_LINE
    seriestype := :path3d
    if plotattributes[:markershape] ≡ :none
        markershape := :circle
    end
    linewidth := 0
    linealpha := 0
    ()
end

# note: don't add dependencies because this really isn't a drop-in replacement

# ---------------------------------------------------------------------------
# lens! - magnify a region of a plot
lens!(args...; kwargs...) = plot!(args...; seriestype = :lens, kwargs...)
export lens!
@recipe function f(::Type{Val{:lens}}, plt::AbstractPlot)  # COV_EXCL_LINE
    sp_index, inset_bbox = plotattributes[:inset_subplots]
    inset_bbox isa NamedTuple || width(inset_bbox) isa Commons.Length{:w, <:Real} ||
        throw(ArgumentError("Inset bounding box needs to in relative coordinates."))
    sp = plt.subplots[sp_index]
    xscale = sp[:xaxis][:scale]
    yscale = sp[:yaxis][:scale]
    xl1, xl2 = xlims(sp)
    yl1, yl2 = ylims(sp)
    # the center and size of the inset in scaled data coordinates
    if inset_bbox isa NamedTuple
        inset_x = map(v -> data_value(sp[:xaxis], v), inset_bbox.x)
        inset_y = map(v -> data_value(sp[:yaxis], v), inset_bbox.y)
        bbx1, bbx2 = minmax(RecipesPipeline.scale_func(xscale).(inset_x)...)
        bby1, bby2 = minmax(RecipesPipeline.scale_func(yscale).(inset_y)...)
        bbx, bby = (bbx1 + bbx2) / 2, (bby1 + bby2) / 2
    else
        xls1, xls2 = RecipesPipeline.scale_func(xscale).((xl1, xl2))
        bbx1 = xls1 + left(inset_bbox).value * (xls2 - xls1)
        bbx2 = bbx1 + width(inset_bbox).value * (xls2 - xls1)
        yls1, yls2 = RecipesPipeline.scale_func(yscale).((yl1, yl2))
        bby1 = yls1 + (1 - bottom(inset_bbox).value) * (yls2 - yls1)
        bby2 = bby1 + height(inset_bbox).value * (yls2 - yls1)
        bbx, bby = (bbx1 + bbx2) / 2, (bby1 + bby2) / 2
        # the box is placed on the canvas, which a flipped axis mirrors
        sp[:xaxis][:flip] && (bbx = xls1 + xls2 - bbx)
        sp[:yaxis][:flip] && (bby = yls1 + yls2 - bby)
    end
    lens_index = last(plt.subplots)[:subplot_index] + 1
    x1, x2 = map(v -> data_value(sp[:xaxis], v), plotattributes[:x])
    y1, y2 = map(v -> data_value(sp[:yaxis], v), plotattributes[:y])
    xs1, xs2 = RecipesPipeline.scale_func(xscale).((x1, x2))
    ys1, ys2 = RecipesPipeline.scale_func(yscale).((y1, y2))

    backup = copy(plotattributes)
    empty!(plotattributes)

    series_plotindex := backup[:series_plotindex]
    seriestype := :path
    primary := false
    linecolor := get(backup, :linecolor, :lightgray)
    if haskey(backup, :linestyle)
        linestyle := backup[:linestyle]
    end
    if haskey(backup, :linewidth)
        linewidth := backup[:linewidth]
    end
    bbx_mag = (xs1 + xs2) / 2
    bby_mag = (ys1 + ys2) / 2
    xi_lens, yi_lens =
        intersection_point(bbx_mag, bby_mag, bbx, bby, abs(bby2 - bby1), abs(bbx2 - bbx1))
    xi_mag, yi_mag =
        intersection_point(bbx, bby, bbx_mag, bby_mag, abs(ys2 - ys1), abs(xs2 - xs1))
    xi_mag, xi_lens = RecipesPipeline.inverse_scale_func(xscale).((xi_mag, xi_lens))
    yi_mag, yi_lens = RecipesPipeline.inverse_scale_func(yscale).((yi_mag, yi_lens))
    # add lines
    if xl1 < xi_lens < xl2 && yl1 < yi_lens < yl2
        @series begin
            primary := false
            subplot := sp_index
            x := ([xi_mag, xi_lens])
            y := ([yi_mag, yi_lens])
            ()
        end
    end
    # add magnification shape
    @series begin
        primary := false
        subplot := sp_index
        x := ([x1, x1, x2, x2, x1])
        y := ([y1, y2, y2, y1, y1])
        ()
    end
    # add subplot
    for series in sp.series_list
        @series begin
            plotattributes = merge(backup, copy(series.plotattributes))
            subplot := lens_index
            primary := false
            # the data of a permuted series is in place already, and its ribbon is a shape of its own
            permute := :none
            series[:permute] ≡ :none || (ribbon := nothing)
            # else an axis with a unit is labelled by it, over the parent
            isnothing(sp[:xaxis][:unit]) || (xguide --> nothing)
            isnothing(sp[:yaxis][:unit]) || (yguide --> nothing)
            xlims := (x1, x2)
            ylims := (y1, y2)
            xflip --> sp[:xaxis][:flip]
            yflip --> sp[:yaxis][:flip]
            # the inset has no categories of its own, it takes the labels of those it shows
            for (letter, v1, v2) in ((:x, x1, x2), (:y, y1, y2))
                axis = sp[get_attr_symbol(letter, :axis)]
                isempty(axis[:discrete_values]) && continue
                shown = findall(v -> min(v1, v2) ≤ v ≤ max(v1, v2), axis[:continuous_values])
                plotattributes[get_attr_symbol(letter, :ticks)] =
                    (axis[:continuous_values][shown], discrete_labels(axis[:discrete_values][shown], axis[:formatter]))
            end
            ()
        end
    end
    nothing
end

@specialize

function intersection_point(xA, yA, xB, yB, h, w)
    s = (yA - yB) / (xA - xB)
    hh, hw = h / 2, w / 2
    # left or right?
    return if -hh ≤ s * hw ≤ hh
        if xA > xB  # right
            xB + hw, yB + s * hw
        else  # left
            xB - hw, yB - s * hw
        end
        # top or bot?
    elseif -hw ≤ hh / s ≤ hw
        if yA > yB  # top
            xB + hh / s, yB + hh
        else  # bottom
            xB - hh / s, yB - hh
        end
    end
end
# ---------------------------------------------------------------------------
# contourf - filled contours

@recipe function f(::Type{Val{:contourf}}, x, y, z)  # COV_EXCL_LINE
    @nospecialize
    fillrange := true
    seriestype := :contour
    ()
end

# ---------------------------------------------------------------------------
# Error Bars

Commons.@attributes function error_style!(plotattributes::AKW)
    # errorbar color should solely determined by markerstrokecolor
    haskey(plotattributes, :marker_z) &&
        RecipesPipeline.reset_kw!(plotattributes, :marker_z)
    haskey(plotattributes, :line_z) && RecipesPipeline.reset_kw!(plotattributes, :line_z)

    msc = if !PlotsBase.is_explicit(plotattributes, :markerstrokecolor) &&
            PlotsBase.is_explicit(plotattributes, :linecolor)
        plotattributes[:linecolor]
    elseif (msc = plotattributes[:markerstrokecolor]) ≡ :match
        plotattributes[:subplot][:foreground_color_subplot]
    elseif msc ≡ :auto
        PlotsBase.get_series_color(
            plotattributes[:linecolor],
            plotattributes[:subplot],
            plotattributes[:series_plotindex],
            plotattributes[:seriestype],
        )
    else
        msc
    end

    seriestype := :path
    markerstrokecolor --> msc
    # the caps are markers in the color of the bars
    markercolor := msc
    (capsize = plotattributes[:errorbar_capsize]) ≡ :auto || (plotattributes[:markersize] = capsize)
    linecolor := msc
    linewidth --> plotattributes[:markerstrokewidth]
    series_annotations := nothing
    label --> ""
end

# if we're passed a tuple of vectors, convert to a vector of tuples
# a number in the tuple stands for every point, where `zip` stopped at it after one
error_zipit(ebar) = istuple(ebar) ? tuple.(ebar...) : ebar

error_tuple(x) = x, x
error_tuple(x::Tuple) = x

function error_coords(errorbar, errordata, otherdata...)
    ed = Vector{float_extended_type(errordata)}(undef, 0)
    od = map(odi -> Vector{float_extended_type(odi)}(undef, 0), otherdata)
    for (i, edi) in enumerate(errordata)
        for (j, odj) in enumerate(otherdata)
            odi = _cycle(odj, i)
            nanappend!(od[j], [odi, odi])
        end
        e = error_tuple(_cycle(errorbar, i))
        # a `missing` error leaves the point without a bar
        e1, e2 = any(ismissing, e) ? (NaN, NaN) : e
        nanappend!(ed, [edi - e1, edi + e2])
    end
    return (ed, od...)
end

# an errorbar takes three points, a NaN and its two ends, so give it the value of its data point
function error_attributes!(plotattributes, n)
    for attr in _segmenting_vector_attributes
        (v = get(plotattributes, attr, nothing)) isa AVec || continue
        plotattributes[attr] = [_cycle(v, i) for i in 1:n for _ in 1:3]
    end
    return
end

# clamp non-NaN values in an array to Base.eps(Float64) for log-scale plots
clamp_to_eps!(ary) = (replace!(x -> x ≤ 0.0 ? Base.eps(Float64) : x, ary); nothing)

# we will create a series of path segments, where each point represents one
# side of an errorbar

@nospecialize

@recipe function f(::Type{Val{:xerror}}, x, y, z)  # COV_EXCL_LINE
    Commons.error_style!(plotattributes)
    markershape := :vline
    xerr = error_zipit(plotattributes[:xerror])
    error_attributes!(plotattributes, length(x))
    if z ≡ nothing
        plotattributes[:x], plotattributes[:y] = error_coords(xerr, x, y)
    else
        plotattributes[:x], plotattributes[:y], plotattributes[:z] =
            error_coords(xerr, x, y, z)
    end
    if :xscale ∈ keys(plotattributes) && plotattributes[:xscale] ≡ :log10
        clamp_to_eps!(plotattributes[:x])
    end
    ()
end
@deps xerror path

@recipe function f(::Type{Val{:yerror}}, x, y, z)  # COV_EXCL_LINE
    Commons.error_style!(plotattributes)
    markershape := :hline
    yerr = error_zipit(plotattributes[:yerror])
    error_attributes!(plotattributes, length(y))
    if z ≡ nothing
        plotattributes[:y], plotattributes[:x] = error_coords(yerr, y, x)
    else
        plotattributes[:y], plotattributes[:x], plotattributes[:z] =
            error_coords(yerr, y, x, z)
    end
    if :yscale ∈ keys(plotattributes) && plotattributes[:yscale] ≡ :log10
        clamp_to_eps!(plotattributes[:y])
    end
    ()
end
@deps yerror path

@recipe function f(::Type{Val{:zerror}}, x, y, z)  # COV_EXCL_LINE
    Commons.error_style!(plotattributes)
    markershape := :hline
    if z ≢ nothing
        zerr = error_zipit(plotattributes[:zerror])
        error_attributes!(plotattributes, length(z))
        plotattributes[:z], plotattributes[:x], plotattributes[:y] =
            error_coords(zerr, z, x, y)
    end
    if :zscale ∈ keys(plotattributes) && plotattributes[:zscale] ≡ :log10
        clamp_to_eps!(plotattributes[:z])
    end
    ()
end
@deps zerror path

# the line of `smooth`, a linear fit on the scales of the axes, so it is drawn straight, or the curve of its function
@recipe function f(::Type{Val{:smooth}}, x, y, z)  # COV_EXCL_LINE
    z ≡ nothing || throw(ArgumentError("`smooth` fits a line to 2d data only"))
    sp = plotattributes[:subplot]
    (fx, ix), (fy, iy) = map(l -> scale_inverse_scale_func(sp[get_attr_symbol(l, :axis)][:scale])[1:2], (:x, :y))
    sx, sy = fx.(x), fy.(y)
    ok = isfinite.(sx) .& isfinite.(sy)
    seriestype := :path
    if !any(ok)
        x := empty(x)
        y := empty(y)
    elseif (smoother = plotattributes[:smooth]) isa Function
        f = smoother(float.(x[ok]), float.(y[ok]))
        # the way through the scale and back can leave the range of the data, where `f` may not be defined
        xs = clamp.(ix.(range(extrema(sx[ok])...; length = 200)), extrema(x[ok])...)
        x := xs
        y := map(f, xs)
    else
        β, α = [sx[ok] ones(count(ok))] \ sy[ok]
        ends = collect(extrema(sx[ok]))
        x := ix.(ends)
        y := iy.(β .* ends .+ α)
    end
    ()
end
@deps smooth path

@specialize

# TODO: move quiver to PlotRecipes

# ---------------------------------------------------------------------------
# quiver

# the vector of an arrow at a point, given as a tuple, a number or a function of the point
_quiver_vector(v::Tuple, pt...) = v
_quiver_vector(v::Real, pt...) = map(_ -> v, pt)
_quiver_vector(f::Function, pt...) = f(pt...)

# `(u, v) = f(x, y)` on the grid of `x` and `y`, as arrows from the grid points
function quiver_field!(plotattributes::AKW)
    (z = plotattributes[:z]) isa Surface || return nothing
    x, y, uv = plotattributes[:x], plotattributes[:y], vec(z.surf)
    # the longest arrow spans the smallest grid step
    gap(v) = minimum(diff(sort(unique(v))); init = Inf)
    scale = min(gap(x), gap(y)) / maximum(v -> hypot(first(v), last(v)), uv; init = 0.0)
    isfinite(scale) || (scale = 1)
    plotattributes[:x], plotattributes[:y] = vec([xi for _ in y, xi in x]), vec([yi for yi in y, _ in x])
    plotattributes[:z] = nothing
    plotattributes[:quiver] = (scale .* first.(uv), scale .* last.(uv))
    is_explicit(plotattributes, :aspect_ratio) || (plotattributes[:aspect_ratio] = :equal)
    return nothing
end

# the arrows of a quiver as one vector per coordinate, for the backends that draw it themselves
function quiver_components(plotattributes::AKW)
    (q = plotattributes[:quiver]) isa Tuple{Vararg{AbstractVector}} && return q
    letters = plotattributes[:z] ≡ nothing ? (:x, :y) : (:x, :y, :z)
    pts = zip((plotattributes[l] for l in letters)...)
    vs = [_quiver_vector(_cycle(error_zipit(q), i), pt...) for (i, pt) in enumerate(pts)]
    return ntuple(k -> getindex.(vs, k), length(letters))
end

# a `NaN`, the point and the tip of each arrow, `z` and `lz` are `nothing` if there are none
function _quiver_points!(x, y, z, lz, xorig, yorig, zorig, velocity, line_z, n)
    for i in 1:n
        # get the starting position
        xi = _cycle(xorig, i)
        yi = _cycle(yorig, i)
        zi = z ≡ nothing ? 0 : _cycle(zorig, i)
        v = _quiver_vector(_cycle(velocity, i), (z ≡ nothing ? (xi, yi) : (xi, yi, zi))...)
        # add the points
        push!(x, NaN, xi, xi + v[1], NaN)
        push!(y, NaN, yi, yi + v[2], NaN)
        z ≡ nothing || push!(z, NaN, zi, zi + v[3], NaN)
        if lz ≢ nothing
            c = _cycle(line_z, i)
            push!(lz, NaN, c, c, NaN)
        end
    end
    return
end

# function apply_series_recipe(plotattributes::AKW, ::Type{Val{:quiver}})
function quiver_using_arrows(plotattributes::AKW)
    is_explicit(plotattributes, :label) || (plotattributes[:label] = "")
    plotattributes[:seriestype] = :path
    isa(plotattributes[:arrow], Arrow) || (plotattributes[:arrow] = arrow())
    is_3d = haskey(plotattributes, :z) && !isnothing(plotattributes[:z])
    velocity = error_zipit(plotattributes[:quiver])
    xorig, yorig = plotattributes[:x], plotattributes[:y]
    zorig = is_3d ? plotattributes[:z] : []

    # for each point, we create an arrow of velocity vi, translated to the x/y coordinates
    x, y = zeros(0), zeros(0)
    z = is_3d ? zeros(0) : nothing
    line_z = get(plotattributes, :line_z, nothing)
    lz = line_z isa AbstractVector ? zeros(0) : nothing
    n = max(length(xorig), length(yorig), is_3d ? 0 : length(zorig))
    _quiver_points!(x, y, z, lz, xorig, yorig, zorig, velocity, line_z, n)
    plotattributes[:x], plotattributes[:y] = x, y
    lz ≡ nothing || (plotattributes[:line_z] = lz)
    return is_3d && (plotattributes[:z] = z)
    # KW[plotattributes]
end

@recipe function f(::Type{Val{:quiver}}, x, y, z)  # COV_EXCL_LINE
    @nospecialize
    quiver_field!(plotattributes)
    quiver_using_arrows(plotattributes)
    ()
end
@deps quiver path

struct VectorField
    f::Function
end

@recipe function f(vf::VectorField)  # COV_EXCL_LINE
    grid(l) = range((l isa Tuple{Real, Real} ? l : (-5, 5))..., length = 11)
    grid(get(plotattributes, :xlims, nothing)), grid(get(plotattributes, :ylims, nothing)), vf.f
end

# --------------------------------------------------------------------
# 1 argument
# --------------------------------------------------------------------

# images - grays
function clamp_greys!(mat::AMat{<:Gray})
    for i in eachindex(mat)
        mat[i].val < 0 && (mat[i] = Gray(0))
        mat[i].val > 1 && (mat[i] = Gray(1))
    end
    return mat
end

@recipe function f(mat::AMat{<:Gray})  # COV_EXCL_LINE
    n, m = map(a -> range(first(a) - 0.5, stop = last(a) + 0.5), axes(mat))

    if is_seriestype_supported(:image)
        seriestype := :image
        yflip --> true
        SliceIt, m, n, Surface(clamp_greys!(mat))
    else
        seriestype := :heatmap
        yflip --> true
        colorbar --> false
        fillcolor --> cgrad([:black, :white])
        SliceIt, m, n, Surface(clamp!(convert(Matrix{Float64}, mat), 0.0, 1.0))
    end
end

@nospecialize

# images - colors
@recipe function f(mat::AMat{T}) where {T <: Colorant}  # COV_EXCL_LINE
    n, m = map(a -> range(first(a) - 0.5, stop = last(a) + 0.5), axes(mat))

    if is_seriestype_supported(:image)
        seriestype := :image
        yflip --> true
        SliceIt, m, n, Surface(mat)
    else
        seriestype := :heatmap
        yflip --> true
        colorbar --> false
        aspect_ratio --> :equal
        z, plotattributes[:fillcolor] = replace_image_with_heatmap(mat)
        SliceIt, m, n, Surface(z)
    end
end

# plotting arbitrary shapes/polygons

@recipe function f(shape::Shape)  # COV_EXCL_LINE
    seriestype --> :shape
    coords(shape)
end

@recipe function f(shapes::AVec{<:Shape})  # COV_EXCL_LINE
    seriestype --> :shape
    # one series of the shapes, apart by NaN, where a row or a column of an attribute gives each shape its value
    for attr in union(_segmenting_array_attributes, _segmenting_vector_attributes)
        if (v = get(plotattributes, attr, nothing)) isa AMat && size(v, 1) == 1
            plotattributes[attr] = vec(v)
        end
    end
    x, y = coords(shapes)
    # concatenated at once, joining pair by pair copies the points over and over
    join(vs) = reduce(vcat, [i == 1 ? v : vcat(NaN, v) for (i, v) in enumerate(vs)])
    join(x), join(y)
end

@recipe function f(shapes::AMat{<:Shape})  # COV_EXCL_LINE
    seriestype --> :shape
    for j in axes(shapes, 2)
        @series coords(vec(shapes[:, j]))
    end
end

# --------------------------------------------------------------------
# 3 arguments
# --------------------------------------------------------------------

# the `:image` backends span the extrema of x and y, so pixel centers become edges
image_edges(v, n) = length(v) == n ? heatmap_edges(v) : v
# a heatmap takes no two ends for more cells
image_span(v, n) = length(v) == 2 && n ≠ 2 ? range(first(v), last(v), n + 1) : v

# images - grays
@recipe function f(x::AVec, y::AVec, mat::AMat{T}) where {T <: Gray}  # COV_EXCL_LINE
    if is_seriestype_supported(:image)
        seriestype := :image
        yflip --> true
        SliceIt, image_edges(x, size(mat, 2)), image_edges(y, size(mat, 1)), Surface(mat)
    else
        seriestype := :heatmap
        yflip --> true
        colorbar --> false
        fillcolor --> cgrad([:black, :white])
        SliceIt, image_span(x, size(mat, 2)), image_span(y, size(mat, 1)), Surface(convert(Matrix{Float64}, mat))
    end
end

# images - colors
@recipe function f(x::AVec, y::AVec, mat::AMat{T}) where {T <: Colorant}  # COV_EXCL_LINE
    if is_seriestype_supported(:image)
        seriestype := :image
        yflip --> true
        SliceIt, image_edges(x, size(mat, 2)), image_edges(y, size(mat, 1)), Surface(mat)
    else
        seriestype := :heatmap
        yflip --> true
        colorbar --> false
        z, plotattributes[:fillcolor] = replace_image_with_heatmap(mat)
        SliceIt, image_span(x, size(mat, 2)), image_span(y, size(mat, 1)), Surface(z)
    end
end

@specialize

# -------------------------------------------------

# TODO: move OHLC to PlotRecipes finance.jl

"Represent Open High Low Close data (used in finance)"
mutable struct OHLC{T <: Real}
    open::T
    high::T
    low::T
    close::T
end
Base.convert(::Type{OHLC}, tup::Tuple) = OHLC(tup...)
# Base.tuple(ohlc::OHLC) = (ohlc.open, ohlc.high, ohlc.low, ohlc.close)

# get one OHLC path
function get_xy(o::OHLC, x, xdiff)
    xl, xm, xr = x - xdiff, x, x + xdiff
    ox = [xl, xm, NaN, xm, xm, NaN, xm, xr]
    oy = [o.open, o.open, NaN, o.low, o.high, NaN, o.close, o.close]
    return ox, oy
end

# get the joined vector
function get_xy(v::AVec{<:OHLC}, x = eachindex(v))
    xdiff = 0.3ignorenan_mean(abs.(diff(x)))
    x_out, y_out = zeros(0), zeros(0)
    for (i, ohlc) in enumerate(v)
        ox, oy = get_xy(ohlc, x[i], xdiff)
        nanappend!(x_out, ox)
        nanappend!(y_out, oy)
    end
    return x_out, y_out
end

# these are for passing in a vector of OHLC objects
# TODO: when I allow `@recipe f(::Type{T}, v::T) = ...` definitions to replace convertToAnyVector,
#       then I should replace these with one definition to convert to a vector of 4-tuples

@nospecialize

@recipe f(x::AVec, ohlc::AVec{<:NTuple{4, Number}}) = x, map(t -> OHLC(t...), ohlc)

@recipe f(xyuv::AVec{<:NTuple}) =
    get(plotattributes, :seriestype, :path) ≡ :ohlc ? map(t -> OHLC(t...), xyuv) :
    RecipesPipeline.unzip(xyuv)

get_xy(v::AVec{<:OHLC}, x::Formatted) =
    ((xs, ys) = get_xy(v, x.data); (Formatted(xs, x.formatter, x.inverse), ys))

@recipe function f(x::AVec, v::AVec{<:OHLC})  # COV_EXCL_LINE
    seriestype := :path
    # the bar width needs the dates as numbers, which the type recipe gives
    x isa AVec{<:Dates.TimeType} &&
        (x = RecipesPipeline._apply_type_recipe(plotattributes, x, :x))
    get_xy(v, x)
end

@recipe function f(v::AVec{<:OHLC})  # COV_EXCL_LINE
    seriestype := :path
    get_xy(v)
end

# the series recipe, when passed vectors of 4-tuples

# -------------------------------------------------

# TODO: everything below here should be either changed to a
#       series recipe or moved to PlotRecipes

# "Sparsity plot... heatmap of non-zero values of a matrix"
# function spy{T<:Real}(z::AMat{T}; kw...)
#     mat = reshape(map(zi->float(zi!=0), z),1,:)
#     xn, yn = size(mat)
#     heatmap(mat; leg=false, yflip=true, aspect_ratio=:equal,
#         xlim=(0.5, xn+0.5), ylim=(0.5, yn+0.5),
#         kw...)
# end

# Only allow matrices through, and make it seriestype :spy so the backend can
# optionally handle it natively.

"""
    spy(A)
    spy!(A)

Plot the sparsity pattern of the matrix `A`: a marker for each nonzero entry at its column and row, with row 1
at the top. The markers take the color of their value, unless all the nonzero values are equal.

# Example
```julia
using SparseArrays
spy(sprandn(50, 50, 0.1))
```
"""
@userplot Spy

@recipe function f(g::Spy)  # COV_EXCL_LINE
    @assert length(g.args) == 1 && typeof(g.args[1]) <: AbstractMatrix
    seriestype := :spy
    mat = g.args[1]
    n, m = axes(mat)
    SliceIt, m, n, Surface(mat)
end

@specialize

find_nnz(A::SparseArrays.AbstractSparseMatrix) = SparseArrays.findnz(A)

# fallback function for finding non-zero elements of non-sparse matrices
function find_nnz(A::AbstractMatrix)
    keysnz = findall(!iszero, A)
    rs = map(k -> k[1], keysnz)
    cs = map(k -> k[2], keysnz)
    zs = A[keysnz]
    return rs, cs, zs
end

@recipe function f(::Type{Val{:spy}}, x, y, z)  # COV_EXCL_LINE
    yflip := true
    # a given `aspect_ratio` is on the subplot by now, not among the series attributes
    plotattributes[:subplot][:aspect_ratio] ≡ :auto && (plotattributes[:aspect_ratio] = 1)
    rs, cs, zs = PlotsBase.find_nnz(z.surf)
    # without entries the limits are those of the whole matrix
    xlims := ignorenan_extrema(isempty(cs) ? axes(z.surf, 2) : cs)
    ylims := ignorenan_extrema(isempty(rs) ? axes(z.surf, 1) : rs)
    limits_modifiers --> :widen

    markershape --> :circle
    markersize --> 1
    markerstrokewidth := 0
    if allequal(zs)
        seriescolor --> :black
    else
        marker_z := zs
    end
    label := ""
    x := cs
    y := rs
    z := nothing
    seriestype := :scatter
    grid --> false
    ()
end

# -------------------------------------------------

@nospecialize

abline!(plt::Plot, a, b; kw...) =
    plot!(plt, [0, 1], [b, b + a]; seriestype = :straightline, kw...)

abline!(args...; kw...) = abline!(current(), args...; kw...)

# -------------------------------------------------
# Complex Numbers

# a vector or matrix, as the recipe for any matrix would take a complex one
@recipe function f(A::AbstractVecOrMat{Complex{T}}) where {T <: Number}  # COV_EXCL_LINE
    xguide --> "Re(x)"
    yguide --> "Im(x)"
    # a histogram of complex numbers counts them over the complex plane
    if get(plotattributes, :seriestype, :path) in (:histogram, :barhist, :stephist)
        seriestype := :histogram2d
    end
    real.(A), imag.(A)
end

# Splits a complex matrix to its real and complex parts
# Reals defaults solid, imaginary defaults dashed
# Label defaults are changed to match the real-imaginary reference / indexing
@recipe function f(x::AbstractArray{<:Real}, y::AbstractVecOrMat{<:Complex})  # COV_EXCL_LINE
    ylabel --> "Re(y)"
    zlabel --> "Im(y)"
    x, real.(y), imag.(y)
end

# Moved in from PlotRecipes - see: http://stackoverflow.com/a/37732384/5075246
"""
    portfoliocomposition(weights, returns)
    portfoliocomposition!(weights, returns)

Show how the composition of a basket shifts with `returns`: row `i` of the matrix `weights` holds the share of
each item at `returns[i]`, and each item is a filled band, so each can take its own label.

# Example
```julia
weights = rand(10, 3)
weights ./= sum(weights, dims = 2)
portfoliocomposition(weights, sort(randn(10)), label = ["A" "B" "C"])
```
"""
@userplot PortfolioComposition

# this shows the shifting composition of a basket of something over a variable
# - "returns" are the dependent variable
# - "weights" are a matrix where the ith row is the composition for returns[i]
# - since each polygon is its own series, you can assign labels easily
@recipe function f(pc::PortfolioComposition)  # COV_EXCL_LINE
    weights, returns = pc.args
    n = length(returns)
    weights = cumsum(weights, dims = 2)
    seriestype := :shape

    # create a filled polygon for each item
    for c in axes(weights, 2)
        sx = vcat(weights[:, c], c == 1 ? zeros(n) : reverse(weights[:, c - 1]))
        sy = vcat(returns, reverse(returns))
        @series (sx, sy)
    end
end

@userplot AreaPlot

@recipe function f(a::AreaPlot; seriestype = :line)  # COV_EXCL_LINE
    y = a.args[end]
    # a gap in one layer adds nothing to the layers above it
    data = cumsum(map(v -> ismissing(v) ? 0 : isnan(v) ? zero(v) : v, y), dims = 2)
    x = length(a.args) == 1 ? (axes(data, 1)) : a.args[1]
    for i in axes(data, 2)
        @series begin
            fillrange := i > 1 ? data[:, i - 1] : 0
            x, data[:, i] .+ 0 .* y[:, i]  # `NaN` where the layer has a gap
        end
    end
end

@specialize
