# browsers can have issue opening files in /tmp (chromium, firefox, ...), so let the user decide.
tmpdir_name()::String = if haskey(ENV, "PLOTSBASE_TMPDIR")
    ENV["PLOTSBASE_TMPDIR"]
else
    tempdir()
end

function replace_image_with_heatmap(z::AbstractMatrix{<:Colorant})
    n, m = size(z)
    colors = palette(vec(z))
    return reshape(1:(n * m), n, m), colors
end

"Build line segments for plotting"
mutable struct Segments{T}
    pts::Vector{T}
end

Segments() = Segments(Float64)
Segments(::Type{T}) where {T} = Segments(T[])
Segments(p::Int) = Segments(NTuple{p, Float64}[])

to_nan(::Type{Float64}) = NaN
to_nan(::Type{NTuple{2, Float64}}) = (NaN, NaN)
to_nan(::Type{NTuple{3, Float64}}) = (NaN, NaN, NaN)

Commons.coords(segs::Segments{Float64}) = segs.pts
Commons.coords(segs::Segments{NTuple{2, Float64}}) =
    (map(p -> p[1], segs.pts), map(p -> p[2], segs.pts))
Commons.coords(segs::Segments{NTuple{3, Float64}}) =
    (map(p -> p[1], segs.pts), map(p -> p[2], segs.pts), map(p -> p[3], segs.pts))

function Base.push!(segments::Segments{T}, vs...) where {T}
    isempty(segments.pts) || push!(segments.pts, to_nan(T))
    foreach(v -> push!(segments.pts, convert(T, v)), vs)
    return segments
end

function Base.push!(segments::Segments{T}, vs::AVec) where {T}
    isempty(segments.pts) || push!(segments.pts, to_nan(T))
    foreach(v -> push!(segments.pts, convert(T, v)), vs)
    return segments
end

# Find minimal type that can contain NaN and x
# To allow use of NaN separated segments with categorical x axis

float_extended_type(x::AbstractArray{T}) where {T} = Union{T, Float64}
float_extended_type(x::AbstractArray{Real}) = Float64

function _resolve_series_colors!(plotattributes::AKW, sp::Subplot, plotIndex)
    # update series color
    scolor = plotattributes[:seriescolor]
    stype = plotattributes[:seriestype]
    # the colors taken from the palette, which a palette given to combined plots replaces
    from_palette = scolor ≡ :auto && !Commons.like_surface(stype) ? [:seriescolor] : Symbol[]
    plotattributes[:seriescolor] = scolor = get_series_color(scolor, sp, plotIndex, stype)

    # update other colors (`linecolor`, `markercolor`, `fillcolor`) <- for grep
    for s in (:line, :marker, :fill)
        csym, asym = Symbol(s, :color), Symbol(s, :alpha)
        black_border = Commons.has_black_border_for_default(stype) && s ≡ :line
        follows = plotattributes[csym] ≡ :match || plotattributes[csym] ≡ :auto && !black_border
        follows && !isempty(from_palette) && push!(from_palette, csym)
        plotattributes[csym] = if plotattributes[csym] ≡ :auto
            get_series_color(
                if black_border
                    sp[:foreground_color_subplot]
                else
                    scolor
                end,
                sp,
                plotIndex,
                stype,
            )
        elseif plotattributes[csym] ≡ :match
            get_series_color(scolor, sp, plotIndex, stype)
        else
            get_series_color(plotattributes[csym], sp, plotIndex, stype)
        end
    end

    # update markerstrokecolor
    msc = plotattributes[:markerstrokecolor]
    if msc ≡ :auto && :markercolor in from_palette || msc ≡ nothing && :seriescolor in from_palette
        push!(from_palette, :markerstrokecolor)
    end
    plotattributes[:markerstrokecolor] = if plotattributes[:markerstrokecolor] ≡ :match
        plot_color(sp[:foreground_color_subplot])
    elseif plotattributes[:markerstrokecolor] ≡ :auto
        get_series_color(plotattributes[:markercolor], sp, plotIndex, stype)
    else
        get_series_color(
            something(plotattributes[:markerstrokecolor], plotattributes[:seriescolor]),
            sp,
            plotIndex,
            stype,
        )
    end

    plotattributes[:auto_colors] = KW(k => plotattributes[k] for k in from_palette)
    return nothing
end

function _ensure_series_gradients!(plotattributes::AKW)
    # if marker_z, fill_z or line_z are set, ensure we have a gradient
    if plotattributes[:marker_z] ≢ nothing
        Commons.ensure_gradient!(plotattributes, :markercolor, :markeralpha)
    end
    if plotattributes[:line_z] ≢ nothing
        Commons.ensure_gradient!(plotattributes, :linecolor, :linealpha)
    end
    if plotattributes[:fill_z] ≢ nothing
        Commons.ensure_gradient!(plotattributes, :fillcolor, :fillalpha)
    end
    # as are these by their `z`, where a palette gives categories
    if plotattributes[:seriestype] in (:contour, :contour3d, :heatmap, :surface)
        for k in (:linecolor, :fillcolor)
            plotattributes[k] isa ColorPalette && (plotattributes[k] = Commons._as_gradient(plotattributes[k]))
        end
    end
    return nothing
end

function _update_series_attributes!(plotattributes::AKW, plt::Plot, sp::Subplot)
    pkg = plt.backend
    globalIndex = plotattributes[:series_plotindex]
    plotIndex = Commons._series_index(plotattributes, sp, twins(sp))

    Commons.aliases_and_autopick(
        plotattributes,
        :linestyle,
        Commons._styleAliases,
        filter(s -> is_style_supported(pkg, s), Commons._all_styles),
        plotIndex,
    )
    # Step paths keep their marker only in the legend. Resolve :auto with the same index as the scatter.
    shapes = (mp = sp[:marker_palette]) ≡ :auto ? Commons._all_markers : Commons._replace_markershape.(mp)
    Commons.aliases_and_autopick(
        plotattributes,
        haskey(plotattributes, :legend_markershape) ? :legend_markershape : :markershape,
        Commons._marker_aliases,
        filter(m -> is_marker_supported(pkg, m), shapes),
        plotIndex,
    )

    # update alphas
    for asym in (:linealpha, :markeralpha, :fillalpha)
        if plotattributes[asym] ≡ nothing
            plotattributes[asym] = plotattributes[:seriesalpha]
        end
    end
    if plotattributes[:markerstrokealpha] ≡ nothing
        plotattributes[:markerstrokealpha] = plotattributes[:markeralpha]
    end

    _resolve_series_colors!(plotattributes, sp, plotIndex)

    if (sa = plotattributes[:series_annotations]) isa SeriesAnnotations
        plotattributes[:series_annotations] = Annotations.match_color(sa, sp[:annotation_font_color])
    end

    # a `missing` value gets no color or marker, as `NaN`
    for k in (:marker_z, :line_z, :fill_z, :markersize)
        v = plotattributes[k]
        v isa AbstractArray && Missing <: eltype(v) && (plotattributes[k] = map(z -> ismissing(z) ? NaN : float(z), v))
    end

    _ensure_series_gradients!(plotattributes)

    # scatter plots don't have a line, and have a shape unless `markershape = :none` is given
    if plotattributes[:seriestype] in (:scatter, :scatterbins, :scatterhist, :scatter3d)
        plotattributes[:linewidth] = 0
        if plotattributes[:markershape] ≡ :none && !is_explicit(plotattributes, :markershape)
            plotattributes[:markershape] = :circle
        end
    end

    # set label, but for the lines of a contour, which the colorbar stands for unless they are given one
    plotattributes[:label] = if plotattributes[:seriestype] ≡ :contour && plotattributes[:label] ≡ :auto
        ""  # COV_EXCL_LINE
    else
        Commons.label_to_string.(plotattributes[:label], globalIndex)
    end

    Commons._replace_linewidth(plotattributes)
    return plotattributes
end

# what `plot!` without data can change on the series drawn so far, the rest goes into their data when they are made
const _updatable_series_attrs = (
    :label, :colorbar_entry, :hover, :arrow,
    :seriescolor, :seriesalpha,
    :linecolor, :linealpha, :linestyle, :linewidth,
    :fillcolor, :fillalpha, :fillstyle,
    :markershape, :markercolor, :markeralpha, :markersize,
    :markerstrokecolor, :markerstrokealpha, :markerstrokestyle, :markerstrokewidth,
)

function _update_series!(plt::Plot, plotattributes::AKW)
    isempty(plt.series_list) && return nothing
    attrs = filter(((k, v),) -> Commons.is_series_attrs(k), plotattributes)
    s = pop!(attrs, :subplot, :auto)
    delete!(attrs, :smooth)  # set by the pipeline
    for k in collect(keys(attrs))
        k in _updatable_series_attrs && continue
        delete!(attrs, k)
        @maxlog_warn "`$k` of a series which is already drawn cannot be changed, ignored."
    end
    shape = get(plotattributes, :markershape_to_add, nothing)  # as for `marker = 10`
    isempty(attrs) && shape ≡ nothing && return nothing
    sps = s ≡ :auto ? plt.subplots : map(i -> get_subplot(plt, i), vcat(s))
    targets = filter(series -> series[:subplot] in sps, plt.series_list)
    n = count(series -> series[:primary], targets)
    foreach(((k, v),) -> _check_columns(k, v, n, "series"), pairs(attrs))
    i = 0
    for series in targets
        primary = series[:primary]
        primary && (i += 1)
        new = KW(k => slice_arg(v, max(i, 1)) for (k, v) in attrs)
        # one label per series, as in a call with data
        lab = get(new, :label, nothing)
        if lab isa RecipesBase.CyclingAttribute || n > 1 && lab isa AVec
            new[:label] = _getvalue(lab, max(i, 1))
        end
        _update_series!(series, new, shape)
        _series_added(plt, series)  # for a backend which keeps what it has drawn
    end
    return nothing
end

function _update_series!(series::Series, new::KW, shape)
    pa, sp = series.plotattributes, series[:subplot]
    primary, st = pa[:primary], pa[:seriestype]
    shape ≢ nothing && !haskey(new, :markershape) && pa[:markershape] ≡ :none && (new[:markershape] = shape)
    # the series made for another one, as error bars, have no label and keep their own shape
    if !primary
        delete!(new, :label)
        pa[:markershape] in (:none, :hline, :vline) &&
            foreach(k -> delete!(new, k), filter(k -> startswith(string(k), "marker"), collect(keys(new))))
    elseif haskey(pa, :legend_markershape) && haskey(new, :markershape)
        new[:legend_markershape] = pop!(new, :markershape)  # its markers are a series of their own
    end

    # whatever followed a changed attribute follows its new value
    follow!(k, old, value) = !haskey(new, k) && pa[k] == old && (pa[k] = value)
    (haskey(new, :markeralpha) || haskey(new, :seriesalpha) && pa[:markeralpha] == pa[:seriesalpha]) &&
        follow!(:markerstrokealpha, pa[:markeralpha], nothing)
    haskey(new, :seriesalpha) &&
        foreach(k -> follow!(k, pa[:seriesalpha], nothing), (:linealpha, :markeralpha, :fillalpha))
    old_marker = pa[:markercolor]
    haskey(new, :seriescolor) &&
        foreach(k -> follow!(k, pa[:seriescolor], :match), (:linecolor, :fillcolor, :markercolor))
    (haskey(new, :markercolor) || pa[:markercolor] ≡ :match) && follow!(:markerstrokecolor, old_marker, :auto)

    for k in (:markershape, :legend_markershape, :linestyle)
        haskey(new, k) || continue
        pkg = sp.plt.backend
        aliases, supported = if k ≡ :linestyle
            Commons._styleAliases, filter(x -> is_style_supported(pkg, x), Commons._all_styles)
        else
            shapes = (mp = sp[:marker_palette]) ≡ :auto ? Commons._all_markers : Commons._replace_markershape.(mp)
            Commons._marker_aliases, filter(x -> is_marker_supported(pkg, x), shapes)
        end
        Commons.aliases_and_autopick(new, k, aliases, supported, series[:series_index])
    end
    haskey(new, :label) &&
        (new[:label] = st ≡ :contour && new[:label] ≡ :auto ? "" : Commons.label_to_string.(new[:label], pa[:series_plotindex]))

    auto_colors = get(pa, :auto_colors, KW())
    merge!(pa, new)
    for k in (:linealpha, :markeralpha, :fillalpha)
        pa[k] ≡ nothing && (pa[k] = pa[:seriesalpha])
    end
    pa[:markerstrokealpha] ≡ nothing && (pa[:markerstrokealpha] = pa[:markeralpha])
    _resolve_series_colors!(pa, sp, series[:series_index])
    # colors left as they were are still those of the palette
    foreach(k -> delete!(auto_colors, k), keys(new))
    merge!(auto_colors, pa[:auto_colors])
    pa[:auto_colors] = auto_colors
    _ensure_series_gradients!(pa)
    st in (:scatter, :scatterbins, :scatterhist, :scatter3d) && (pa[:linewidth] = 0)
    Commons._replace_linewidth(pa)
    return nothing
end

# the colors a series took from the palette of its subplot, taken again unless changed since
function _recolor_series!(series::Series, sp::Subplot)
    auto_colors = get(series, :auto_colors, nothing)
    (auto_colors ≡ nothing || isempty(auto_colors)) && return nothing
    color = get_series_color(:auto, sp, series[:series_index], series[:seriestype])
    for (k, old) in auto_colors
        series[k] == old && (series[k] = auto_colors[k] = color)
    end
    return nothing
end

"""
1-row matrices will give an element
multi-row matrices will give a column
anything else is returned as-is
"""
function slice_arg(v::AMat, idx::Int)
    isempty(v) && return v
    c = mod1(idx, size(v, 2))
    m, n = axes(v)
    return size(v, 1) == 1 ? v[first(m), n[c]] : v[:, n[c]]
end
slice_arg(wrapper::InputWrapper, idx) = wrapper.obj
slice_arg(v::NTuple{2, Union{AMat, RecipesBase.CyclingAttribute{<:AMat}}}, idx::Int) = slice_arg(v[1], idx), slice_arg(v[2], idx)
function slice_arg(v::RecipesBase.CyclingAttribute{<:AMat}, idx::Int)
    x = slice_arg(v.value, idx)
    return x isa AbstractArray ? RecipesBase.cycle(x) : x  # a single value goes to all points anyway
end
slice_arg(v::RecipesBase.CyclingAttribute, idx) = v
slice_arg(v, idx) = v

# cheaper at run time than `isa Union{AMat, CyclingAttribute{<:AMat}}`, which counts for many series
_is_row(v) = v isa AMat || v isa RecipesBase.CyclingAttribute && v.value isa AMat

# a row or a matrix with several columns does not start over, unlike `cycle(v)`
function _check_columns(k::Symbol, v::AMat, n::Union{Int, Function}, what::String, i::Int = n)
    ncols = size(v, 2)
    1 < ncols < i || return nothing
    total = n isa Function ? n() : n
    ncols < total && throw(
        ArgumentError(
            "`$k` has $ncols columns for $total $what, give one column for each or `cycle(...)` to start over",
        ),
    )
    return nothing
end
_check_columns(k::Symbol, v::NTuple{2, Union{AMat, RecipesBase.CyclingAttribute{<:AMat}}}, args...) =
    foreach(x -> _check_columns(k, x, args...), v)
_check_columns(k::Symbol, v, args...) = nothing

"""
given an argument key `k`, extract the argument value for this index,
and set into plotattributes[k]. Matrices are sliced by column.
if nothing is set (or container is empty), return the existing value.
"""
function slice_arg!(
        plotattributes_in,
        plotattributes_out,
        k::Symbol,
        idx::Int,
        remove_pair::Bool,
    )
    v = get(plotattributes_in, k, plotattributes_out[k])
    # a row given to `default` is sliced like one given to the plot
    plotattributes_out[k] = k ∉ Commons._plot_attrs ? slice_arg(v, idx) : v
    remove_pair && RecipesPipeline.reset_kw!(plotattributes_in, k)
    return nothing
end

function _slice_series_attrs!(
        plotattributes::AKW,
        plt::Plot,
        sp::Subplot,
        commandIndex::Int,
        nseries::Union{Int, Function} = 0,  # of the call, to check the columns of attributes, `0` for no check
    )
    z = get(plotattributes, :z, nothing)
    z isa Surface && (z = z.surf)
    is_heatmap = get(plotattributes, :seriestype, nothing) ≡ :heatmap && z isa AMat
    for k in keys(_series_defaults)
        if is_heatmap && k in (:seriesalpha, :fillalpha) && get(plotattributes, k, nothing) isa AMat &&
                size(plotattributes[k]) == size(z)
            continue  # one alpha per cell
        end
        # the first two series never fail, skip the dispatch for the others' many single values
        row = get(plotattributes, k, _series_defaults[k])
        commandIndex > 2 && (row isa AMat || row isa Tuple) && _check_columns(k, row, nseries, "series", commandIndex)
        v = _series_defaults[k]
        if haskey(plotattributes, k)
            slice_arg!(plotattributes, plotattributes, k, commandIndex, false)
        elseif _is_row(v)  # a row given to `default`
            plotattributes[k] = slice_arg(v, commandIndex)
        end
    end
    return plotattributes
end
# -----------------------------------------------------------------------------

# transparency makes vector files slow to print, so blend it into an opaque background
function grid_color(sp, color, α)
    c, bg = plot_color(color, α), plot_color(sp[:background_color_inside])
    (Colors.alpha(bg) < 1 || iszero(Colors.alpha(c))) && return c
    # PGFPlotsX and polar GR draw the grid over these
    any(s -> s[:seriestype] in (:heatmap, :image) || isfilledcontour(s), series_list(sp)) && return c
    return Colors.weighted_color_mean(Colors.alpha(c), RGB{Float64}(c), RGB{Float64}(bg))
end

# the alpha of each cell, laid out as the input `z`, which GR gets transposed
function heatmap_alpha(series, z; transposed = false)
    a = series[:fillalpha]
    a isa AbstractMatrix && size(a) == (transposed ? reverse(size(z)) : size(z)) ||
        return uniform_fillalpha(series)
    return transposed ? permutedims(a) : a
end

# the backends take ascending coordinates, so descending ones are reversed along with their cells
function ascending_heatmap!(plotattributes)
    for (letter, dims) in ((:x, 2), (:y, 1))
        v = plotattributes[letter]
        (issorted(v) || !issorted(v; rev = true)) && continue
        z = plotattributes[:z].surf
        for k in (:fillalpha, :seriesalpha)
            a = plotattributes[k]
            a isa AbstractMatrix && size(a) == size(z) && (plotattributes[k] = reverse(a; dims))
        end
        plotattributes[letter] = reverse(v)
        plotattributes[:z] = RecipesPipeline.Surface(reverse(z; dims))
    end
    return plotattributes[:x], plotattributes[:y], plotattributes[:z]
end

# a colorbar, a resampled heatmap and the backends without per cell alpha draw with no alpha for a matrix
uniform_fillalpha(series) = series[:fillalpha] isa AbstractMatrix ? nothing : get_fillalpha(series)

function __heatmap_edges(v::AVec, isedges::Bool, ispolar::Bool)
    length(v) == 1 &&
        return first(v) .+ [ispolar ? max(-first(v), -0.5) : -0.5, 0.5]
    isedges && return v
    # `isedges = true` means that v is a vector which already describes edges
    # and does not need to be extended.
    vmin, vmax = ignorenan_extrema(v)
    # index through `firstindex` / `lastindex`, `v` may be offset
    lo, hi = firstindex(v), lastindex(v)
    extra_min = ispolar ? min(v[lo], 0.5(v[lo + 1] - v[lo])) : 0.5(v[lo + 1] - v[lo])
    extra_max = 0.5(v[hi] - v[hi - 1])
    mids = [0.5(v[i] + v[i + 1]) for i in lo:(hi - 1)]
    return vcat(vmin - extra_min, mids, vmax + extra_max)
end

_heatmap_edges(::Val{true}, v::AVec, ::Symbol, isedges::Bool, ispolar::Bool) =
    __heatmap_edges(v, isedges, ispolar)

function _heatmap_edges(::Val{false}, v::AVec, scale::Symbol, isedges::Bool, ispolar::Bool)
    f, invf = scale_inverse_scale_func(scale)
    return invf.(__heatmap_edges(f.(v), isedges, ispolar))
end

"create an (n+1) list of the outsides of heatmap rectangles"
heatmap_edges(
    v::AVec,
    scale::Symbol = :identity,
    isedges::Bool = false,
    ispolar::Bool = false,
) = _heatmap_edges(Val(scale ≡ :identity), v, scale, isedges, ispolar)

# the points an `interpolate`d heatmap is colored between: the centers and edges of its cells, where `z` repeats the
# outer values so the whole of each cell is filled, as plotly does
function heatmap_interpolation_grid(x::AVec, xscale::Symbol, y::AVec, yscale::Symbol, z::AMat)
    function points(v, edges, scale)
        f, invf = scale_inverse_scale_func(scale)
        centers = length(v) < length(edges) ? v : invf.((f.(v[1:(end - 1)]) .+ f.(v[2:end])) ./ 2)
        nodes = zeros(float(promote_type(eltype(edges), eltype(centers))), 2length(centers) + 1)
        nodes[1:2:end] = edges
        nodes[2:2:end] = centers
        return nodes
    end
    # the value at an edge is the mean of the finite values of the cells it joins, so only the quads
    # inside a `NaN` cell touch a `NaN` point
    cells(n) = map(k -> iseven(k) ? ((k ÷ 2):(k ÷ 2)) : max((k + 1) ÷ 2 - 1, 1):min((k + 1) ÷ 2, n), 1:(2n + 1))
    xe, ye = heatmap_edges(x, xscale, y, yscale, size(z))
    cy, cx = cells(size(z, 1)), cells(size(z, 2))
    zi = map(Iterators.product(cy, cx)) do (r, c)
        vals = filter(!isnan, float.(view(z, r, c)))
        isempty(vals) ? NaN : Statistics.mean(vals)
    end
    return points(x, xe, xscale), points(y, ye, yscale), zi
end

function heatmap_edges(
        x::AVec,
        xscale::Symbol,
        y::AVec,
        yscale::Symbol,
        z_size::NTuple{2, Int},
        ispolar::Bool = false,
    )
    nx, ny = length(x), length(y)
    ismidpoints = z_size == (ny, nx)
    isedges = z_size == (ny - 1, nx - 1)
    (ismidpoints || isedges) ||
        """
    Length of x & y does not match the size of z.
    Must be either `size(z) == (length(y), length(x))` (x & y define midpoints)
    or `size(z) == (length(y) - 1, length(x) - 1)` (x & y define edges).
    """ |>
        ArgumentError |>
        throw
    return (
        _heatmap_edges(Val(xscale ≡ :identity), x, xscale, isedges, false),
        _heatmap_edges(Val(yscale ≡ :identity), y, yscale, isedges, ispolar),  # special handle for `r` in polar plots
    )
end

# halfway between neighbours, and as far again past the first and last
function _cell_edges(v::AVec)
    length(v) == 1 && return [first(v) - 0.5, first(v) + 0.5]
    mids = (v[begin:(end - 1)] .+ v[(begin + 1):end]) ./ 2
    return vcat(2first(v) - first(mids), mids, 2last(v) - last(mids))
end

"the corners of the cells of a heatmap on a curvilinear grid, from their centers"
function heatmap_corners(v::AMat, scale::Symbol = :identity)
    f, invf = scale_inverse_scale_func(scale)
    return invf.(mapslices(_cell_edges, mapslices(_cell_edges, f.(v); dims = 2); dims = 1))
end

# a matrix gives the centers of the cells, the size of `z`, or their corners, one more along both sides
function heatmap_corners(v::AMat, scale::Symbol, z_size::NTuple{2, Int})
    sizes = (z_size, reverse(z_size))
    size(v) in sizes && return heatmap_corners(v, scale)
    size(v) .- 1 in sizes && return v
    return "x and y matrices must have the size of z, for the centers of the cells, or one more along both sides, for their corners" |>
        ArgumentError |>
        throw
end

function heatmap_edges(
        x::AMat,
        xscale::Symbol,
        y::AMat,
        yscale::Symbol,
        z_size::NTuple{2, Int},
        ::Bool = false,
    )
    size(x) == size(y) || throw(ArgumentError("x and y matrices must have the same size"))
    return heatmap_corners(x, xscale, z_size), heatmap_corners(y, yscale, z_size)
end

is_uniformly_spaced(v; tol = 1.0e-6) =
let dv = diff(v)
    maximum(dv) - minimum(dv) < tol * mean(abs.(dv))
end

function convert_to_polar(theta, r, r_extrema = ignorenan_extrema(r))
    rmin, rmax = r_extrema
    r = @. (r - rmin) / (rmax - rmin)
    x = @. r * cos(theta)
    y = @. r * sin(theta)
    return x, y
end

fakedata(sz::Int...) = fakedata(Random.seed!(SEED), sz...)

function fakedata(rng::Random.AbstractRNG, sz...)
    y = zeros(sz...)
    for r in 2:size(y, 1)
        y[r, :] = 0.95vec(y[r - 1, :]) + randn(rng, size(y, 2))
    end
    return y
end

isijulia() = :IJulia in nameof.(collect(values(Base.loaded_modules)))

isautop(sp::Subplot) = sp[:projection_type] ≡ :auto
isortho(sp::Subplot) = sp[:projection_type] ∈ (:ortho, :orthographic)
ispersp(sp::Subplot) = sp[:projection_type] ∈ (:persp, :perspective)

# recursively merge kw-dicts, e.g. for merging extra_kwargs / extra_plot_kwargs in plotly)
recursive_merge(x::AbstractDict...) = mergewith(recursive_merge, x...)
# if values are not AbstractDicts, take the last definition (as does merge)
recursive_merge(x...) = x[end]

nanappend!(a::AbstractVector, b) = (push!(a, NaN); append!(a, b); nothing)

# compute one side of a fill range from a ribbon
function make_fillrange_side(y::AVec, rib)
    frs = zeros(axes(y))
    for (i, yi) in pairs(y)
        frs[i] = yi + _getvalue(rib, i)
    end
    return frs
end

# turn a ribbon into a fillrange
function make_fillrange_from_ribbon(kw::AKW)
    y, rib = kw[:y], kw[:ribbon]
    rib = rib isa AVec && length(rib) == 2 && all(r -> r isa AVec, rib) ? Tuple(rib) : wraptuple(rib)
    rib1, rib2 = -first(rib), last(rib)
    # kw[:ribbon] = nothing
    kw[:fillrange] = make_fillrange_side(y, rib1), make_fillrange_side(y, rib2)
    return (get(kw, :fillalpha, nothing) ≡ nothing) && (kw[:fillalpha] = 0.5)
end

# turn a tuple of fillranges into one path, a polygon for each run where both are finite, split by NaNs
function concatenate_fillrange(x, y::Tuple)
    lo, hi = collect(first(y)), collect(last(y))
    xs, ys = Float64[], Float64[]
    for r in DataSeries.iter_segments(x, lo, hi)
        isempty(xs) || (push!(xs, NaN); push!(ys, NaN))
        append!(xs, x[r], reverse(x[r]))
        append!(ys, lo[r], reverse(hi[r]))
    end
    return xs, ys
end

get_sp_lims(sp::Subplot, letter::Symbol) = axis_limits(sp, letter)

"""
    xlims([plt])

Returns the x axis limits of the current plot or subplot
"""
xlims(sp::Subplot) = get_sp_lims(sp, :x)

"""
    ylims([plt])

Returns the y axis limits of the current plot or subplot
"""
ylims(sp::Subplot) = get_sp_lims(sp, :y)

"""
    zlims([plt])

Returns the z axis limits of the current plot or subplot
"""
zlims(sp::Subplot) = get_sp_lims(sp, :z)

# an aspect ratio widens the limits to the plot area, which is only known once the plot is laid out
function _layout_for_aspect_ratio(plt::Plot)
    any(sp -> get_aspect_ratio(sp) ≢ :none && !RecipesPipeline.is3d(sp), plt.subplots) && prepare_output(plt)
    return plt
end

xlims(plt::Plot, sp_idx::Int = 1) = xlims(_layout_for_aspect_ratio(plt)[sp_idx])
ylims(plt::Plot, sp_idx::Int = 1) = ylims(_layout_for_aspect_ratio(plt)[sp_idx])
zlims(plt::Plot, sp_idx::Int = 1) = zlims(plt[sp_idx])
xlims(sp_idx::Int = 1) = xlims(current(), sp_idx)
ylims(sp_idx::Int = 1) = ylims(current(), sp_idx)
zlims(sp_idx::Int = 1) = zlims(current(), sp_idx)

# `(x = ..., y = ...)` sets each axis on its own, and a row of them does so per subplot,
# which is how `getattr` answers for an axis attribute asked without a letter
_is_per_axis(v) = v isa NamedTuple && !isempty(v) && keys(v) ⊆ (:x, :y, :z)
_is_per_axis(v::AbstractArray) = !isempty(v) && all(_is_per_axis, v)
_for_axis(v::NamedTuple, letter) = haskey(v, letter) ? Some(v[letter]) : nothing
_for_axis(v::AbstractArray, letter) =
    all(nt -> haskey(nt, letter), v) ? Some(map(nt -> nt[letter], v)) : nothing

# a named type, `isa` with `{<:T}` written in place builds the type again on every call
const _Lengths = Union{AbsoluteLength, AbstractArray{<:AbsoluteLength}}

_font_points(m::AbsoluteLength) = round(Int, Commons.to_points(m))
_font_points(v::AbstractArray) = map(_font_points, v)

const _plottext_attrs = (:title, :plot_title, :plot_xlabel, :plot_ylabel, :legend_title, :colorbar_title, :guide, :xguide, :yguide, :zguide)

_font_attr(k, p) = Symbol(k, :_font_, p == :pointsize ? :size : p)
const _font_fields = (:family, :halign, :valign, :rotation, :color, :pointsize, :weight)

# a `Char`, `Symbol` or `CategoricalValue`, unlike a number, which is drawn as it is
_is_text_value(x) = !(x isa Union{AbstractString, Number, Nothing, Missing, Tuple, NamedTuple, AbstractArray, PlotText, RecipesBase.CyclingAttribute{<:AMat}})

# such a title or guide is a string, a `PlotText` one is its string with the font attributes its font sets off the
# defaults, and a row of them (one per subplot) is a row of strings with a row for each font attribute
function _split_plottext!(plotattributes::AKW)
    dflt = font()
    for k in _plottext_attrs
        v = get(plotattributes, k, nothing)
        if _is_text_value(v)
            plotattributes[k] = string(v)
        elseif v ≡ nothing && haskey(plotattributes, k) && k ∈ (:title, :plot_title, :plot_xlabel, :plot_ylabel)
            plotattributes[k] = ""
        elseif v isa PlotText
            plotattributes[k] = v.str
            for p in _font_fields
                getfield(v.font, p) == getfield(dflt, p) && continue
                get!(plotattributes, _font_attr(k, p), getfield(v.font, p))
            end
        elseif v isa AbstractArray && any(x -> x isa PlotText || _is_text_value(x), v)
            # not `map`, which keeps a `CategoricalArray` categorical
            plotattributes[k] = [x isa PlotText ? x.str : _is_text_value(x) ? string(x) : x for x in v]
            for p in _font_fields
                sets(x) = x isa PlotText && getfield(x.font, p) != getfield(dflt, p)
                any(sets, v) || continue
                vals = map(x -> sets(x) ? getfield(x.font, p) : default(_font_attr(k, p)), v)
                get!(plotattributes, _font_attr(k, p), vals)
            end
        end
    end
    return plotattributes
end

_replace_scale_alias(scale) = scale
_replace_scale_alias(scale::Symbol) = get(Commons._scale_aliases, scale, scale)
_replace_scale_alias(scales::AbstractArray) = map(_replace_scale_alias, scales)

function RecipesBase.force_attribute!(plotattributes::AbstractDict{Symbol, Any}, k::Symbol, v)
    plotattributes[k] = v
    attr = RecipesBase.canonical_key(k)
    # the magic ones override their lettered attributes in `preprocess_attributes!`, and `link` is the plot's
    if attr in (:link, :grid, :minorgrid, :showaxis) || !Commons.is_axis_attr_noletter(attr)
        return v
    end
    # a type recipe is for one axis only
    letter = get(plotattributes, :letter, nothing)
    for l in (letter ≡ nothing ? (:x, :y, :z) : (letter,))
        lk = get_attr_symbol(l, attr)
        if !_is_per_axis(v)
            plotattributes[lk] = v
        elseif _for_axis(v, l) ≢ nothing  # split later, into the letters which are not there
            RecipesPipeline.reset_kw!(plotattributes, lk)
        end
    end
    return v
end

"Handle all preprocessing of args... break out colors/sizes/etc and replace aliases."
function Commons.preprocess_attributes!(plotattributes::AKW; recipe = false)
    Commons.replaceAliases!(plotattributes, Commons._keyAliases)
    _split_plottext!(plotattributes)

    # a named tuple for a magic attribute sets the attributes it names, as `getattr` reads them
    for k in collect(keys(plotattributes))
        (v = plotattributes[k]) isa NamedTuple || continue
        letter, base = if k ∈ Commons._lettered_all_axis_attrs
            Symbol(first(string(k))), Symbol(chop(string(k), head = 1, tail = 0))
        else
            nothing, k
        end
        (components = get(Commons._magic_components, base, nothing)) ≡ nothing && continue
        delete!(plotattributes, k)
        for (c, cv) in pairs(v)
            c = get(Commons._keyAliases, c, c)
            if c ∈ components
                plotattributes[letter ≡ nothing ? c : get_attr_symbol(letter, c)] = cv
            else
                @maxlog_warn "`$c` is not one of the attributes `$k` sets, ignored."
            end
        end
    end
    for k in Commons._axis_attrs
        v = get(plotattributes, k, nothing)
        _is_per_axis(v) || continue
        delete!(plotattributes, k)
        for letter in (:x, :y, :z)
            lk = get_attr_symbol(letter, k)
            haskey(plotattributes, lk) && continue
            (val = _for_axis(v, letter)) ≡ nothing || (plotattributes[lk] = something(val))
        end
    end

    for k in (:scale, :xscale, :yscale, :zscale, :colorbar_scale)
        if haskey(plotattributes, k)
            plotattributes[k] = _replace_scale_alias(plotattributes[k])
        end
    end

    # what a magic attribute without a letter sets does not replace what is given with one,
    # except in a recipe, where `grid := false` has to
    common = recipe ? plotattributes : KW()

    # handle axis args common to all axis
    args = wraptuple(RecipesPipeline.pop_kw!(plotattributes, :axis, ()))
    showarg = wraptuple(RecipesPipeline.pop_kw!(plotattributes, :showaxis, ()))
    showarg = map(a -> a isa AbstractString ? Symbol(a) : a, showarg)  # a string would be taken for a guide
    for arg in wraptuple((args..., showarg...))
        for letter in (:x, :y, :z)
            process_axis_arg!(common, arg, letter)
        end
    end
    # handle axis args
    for letter in (:x, :y, :z)
        asym = get_attr_symbol(letter, :axis)
        args = RecipesPipeline.pop_kw!(plotattributes, asym, ())
        if !(typeof(args) <: Axis)
            for arg in wraptuple(args)
                process_axis_arg!(plotattributes, arg, letter)
            end
        end
        ssym = get_attr_symbol(letter, :showaxis)
        haskey(plotattributes, ssym) && (plotattributes[ssym] = Commons.showaxis.(plotattributes[ssym], letter))
    end

    # handle grid args common to all axes
    processGridArg! = Commons.process_grid_attr!
    args = RecipesPipeline.pop_kw!(plotattributes, :grid, ())
    for arg in wraptuple(args)
        for letter in (:x, :y, :z)
            processGridArg!(common, arg, letter)
        end
    end
    # handle individual axes grid args
    for letter in (:x, :y, :z)
        gridsym = get_attr_symbol(letter, :grid)
        args = RecipesPipeline.pop_kw!(plotattributes, gridsym, ())
        for arg in wraptuple(args)
            processGridArg!(plotattributes, arg, letter)
        end
    end
    # handle minor grid args common to all axes
    args = RecipesPipeline.pop_kw!(plotattributes, :minorgrid, ())
    for arg in wraptuple(args)
        for letter in (:x, :y, :z)
            Commons.process_minor_grid_attr!(common, arg, letter)
        end
    end
    # handle individual axes grid args
    for letter in (:x, :y, :z)
        gridsym = get_attr_symbol(letter, :minorgrid)
        args = RecipesPipeline.pop_kw!(plotattributes, gridsym, ())
        for arg in wraptuple(args)
            Commons.process_minor_grid_attr!(plotattributes, arg, letter)
        end
    end
    # handle font args common to all axes
    for fontname in (:tick_font, :guide_font)
        args = RecipesPipeline.pop_kw!(plotattributes, fontname, ())
        for arg in wraptuple(args)
            for letter in (:x, :y, :z)
                Commons.process_font_attr!(
                    common,
                    get_attr_symbol(letter, fontname),
                    arg,
                )
            end
        end
    end
    # handle individual axes font args
    for letter in (:x, :y, :z)
        for fontname in (:tick_font, :guide_font)
            args = RecipesPipeline.pop_kw!(
                plotattributes,
                get_attr_symbol(letter, fontname),
                (),
            )
            for arg in wraptuple(args)
                Commons.process_font_attr!(
                    plotattributes,
                    get_attr_symbol(letter, fontname),
                    arg,
                )
            end
        end
    end
    recipe || for (k, v) in common
        get!(plotattributes, k, v)
    end

    # validate the limits modifiers once here, so `axis_limits` only resolves `:auto`
    for (letter, k) in (
            ("", :limits_modifiers),
            (:x, :xlimits_modifiers),
            (:y, :ylimits_modifiers),
            (:z, :zlimits_modifiers),
        )
        haskey(plotattributes, k) && (
            plotattributes[k] = Axes.normalize_limits_modifiers(letter, plotattributes[k])
        )
    end

    # handle axes args
    for k in Commons._axis_attrs
        if haskey(plotattributes, k) && k ≢ :link
            v = plotattributes[k]
            for letter in (:x, :y, :z)
                lk = get_attr_symbol(letter, k)
                if !is_explicit(plotattributes, lk)
                    plotattributes[lk] = v
                end
            end
        end
    end

    # fonts
    for fontname in (
            :title_font,
            :legend_title_font,
            :plot_title_font,
            :plot_xlabel_font,
            :plot_ylabel_font,
            :colorbar_title_font,
            :colorbar_tick_font,
            :legend_font,
            :annotation_font,
        )
        args = RecipesPipeline.pop_kw!(plotattributes, fontname, ())
        for arg in wraptuple(args)
            Commons.process_font_attr!(plotattributes, fontname, arg)
        end
    end

    # a font size in lengths, as `10pt` or `4mm`, is turned into points
    for (k, v) in plotattributes
        v isa _Lengths && endswith(string(k), "font_size") &&
            (plotattributes[k] = _font_points(v))
    end

    for (k, v) in plotattributes
        (k ∈ (:font_weight, :font_weight_subplot) || endswith(string(k), "font_weight")) || continue
        foreach(w -> w ≡ :match || Commons.check_font_weight(w), v isa AbstractArray ? v : (v,))
    end

    # handle line args
    for arg in wraptuple(RecipesPipeline.pop_kw!(plotattributes, :line, ()))
        Commons.process_line_attr(plotattributes, arg)
    end

    if haskey(plotattributes, :seriestype) &&
            haskey(Commons._typeAliases, plotattributes[:seriestype])
        plotattributes[:seriestype] = Commons._typeAliases[plotattributes[:seriestype]]
    end

    # handle marker args... default to ellipse if shape not set
    anymarker = false
    for arg in wraptuple(get(plotattributes, :marker, ()))
        Commons.process_marker_attr(plotattributes, arg)
        anymarker = true
    end
    RecipesPipeline.reset_kw!(plotattributes, :marker)
    if is_explicit(plotattributes, :markershape)
        plotattributes[:markershape] =
            Commons._replace_markershape(plotattributes[:markershape])
    elseif anymarker
        plotattributes[:markershape_to_add] = :circle  # add it after _apply_recipe
    end

    # handle fill
    for arg in wraptuple(get(plotattributes, :fill, ()))
        Commons.process_fill_attr(plotattributes, arg)
    end
    RecipesPipeline.reset_kw!(plotattributes, :fill)

    # handle series annotations
    if haskey(plotattributes, :series_annotations)
        plotattributes[:series_annotations] =
            series_annotations(wraptuple(plotattributes[:series_annotations])...)
    end

    # convert into strokes and brushes
    if haskey(plotattributes, :arrow)
        a = plotattributes[:arrow]
        # a row gives each series its own
        plotattributes[:arrow] =
            a isa AbstractMatrix ? map(Arrows._to_arrow, a) : Arrows._to_arrow(a)
    end

    # legends - defaults are set in `src/components.jl` (see `@add_attributes`)
    if haskey(plotattributes, :legend_position)
        plotattributes[:legend_position] =
            Commons.convert_legend_value(plotattributes[:legend_position])
    end
    if haskey(plotattributes, :colorbar)
        plotattributes[:colorbar] = Commons.convert_legend_value(plotattributes[:colorbar])
    end

    # framestyle
    if haskey(plotattributes, :framestyle) &&
            haskey(Commons._framestyle_aliases, plotattributes[:framestyle])
        plotattributes[:framestyle] =
            Commons._framestyle_aliases[plotattributes[:framestyle]]
    end

    # contours
    if haskey(plotattributes, :levels)
        Commons.check_contour_levels(plotattributes[:levels])
    end
    return nothing
end

"""
Allows temporary setting of backend and defaults for PlotsBase. Settings apply only for the `do` block.  Example:
```
with(:gr, size=(400,400), seriestype=:histogram) do
  plot(rand(10))
  plot(rand(10))
end
```
A scoped value of PlotsBase, such as `SAVEFIG_OVERWRITE`, is set with a pair: `with(PlotsBase.SAVEFIG_OVERWRITE => false) do ... end`.
"""
with(f::Function, p::Pair{<:ScopedValue}, ps::Pair{<:ScopedValue}...) = Base.ScopedValues.with(f, p, ps...)

function with(f::Function, args...; scalefonts = nothing, kw...)
    new_defs = KW(kw)

    if :canvas in args
        new_defs[:xticks] = nothing
        new_defs[:yticks] = nothing
        new_defs[:grid] = false
        new_defs[:legend_position] = false
    end

    # save the backend
    old_backend = backend_name()

    for arg in args
        # change backend ?
        arg isa Symbol && if arg ∈ backends()
            Base.invokelatest(backend, arg)
        end

        # TODO: generalize this strategy to allow args as much as possible
        #       as in:  with(:gr, :scatter, :legend, :grid) do; ...; end
        # TODO: can we generalize this enough to also do something similar in the plot commands??

        k = :legend
        if arg in (k, :leg)
            new_defs[k] = true
        end

        k = :grid
        if arg == k
            new_defs[k] = true
        end
    end

    # `grid` stands for the per axis `xgrid`, `ygrid`..., which are the ones to save and restore
    preprocess_attributes!(new_defs)
    Fonts._split_fontsize!(new_defs)
    old_defs = KW(k => default(k) for k in keys(new_defs))

    # now set all those defaults
    default(; new_defs...)
    scalefonts ≡ nothing || scalefontsizes(scalefonts)

    # call the function
    ret = Base.invokelatest(f)

    # put the defaults back
    scalefonts ≡ nothing || resetfontsizes()
    default(; old_defs...)

    # revert the backend
    old_backend != backend_name() && backend(old_backend)

    # return the result of the function
    return ret
end

const _convert_sci_unicode_dict = Dict(
    '⁰' => "0",
    '¹' => "1",
    '²' => "2",
    '³' => "3",
    '⁴' => "4",
    '⁵' => "5",
    '⁶' => "6",
    '⁷' => "7",
    '⁸' => "8",
    '⁹' => "9",
    '⁻' => "-",
    "×10" => "×10^{",
)

# converts unicode scientific notation, as returned by Showoff,
# to a tex-like format (supported by gr, pythonplot, and pgfplotsx).

function convert_sci_unicode(label::AbstractString)
    for key in keys(_convert_sci_unicode_dict)
        label = replace(label, key => _convert_sci_unicode_dict[key])
    end
    occursin("×10^{", label) && (label = string(label, "}"))
    return label
end

function ___straightline_data(xl, yl, x, y, exp_fact)
    x_vals, y_vals = if y[1] == y[2]
        if x[1] == x[2]
            error("Two identical points cannot be used to describe a straight line.")
        else
            [xl[1], xl[2]], [y[1], y[2]]
        end
    elseif x[1] == x[2]
        [x[1], x[2]], [yl[1], yl[2]]
    else
        # get a and b from the line y = a * x + b through the points given by
        # the coordinates x and x
        b = y[1] - (y[1] - y[2]) * x[1] / (x[1] - x[2])
        a = (y[1] - y[2]) / (x[1] - x[2])
        # get the data values
        xdata = [
            clamp(x[1] + (x[1] - x[2]) * (ylim - y[1]) / (y[1] - y[2]), xl...) for ylim in yl
        ]

        xdata, a .* xdata .+ b
    end
    # expand the data outside the axis limits, by a certain factor too improve
    # plotly(js) and interactive behaviour
    return (
        x_vals .+ (x_vals[2] - x_vals[1]) .* exp_fact,
        y_vals .+ (y_vals[2] - y_vals[1]) .* exp_fact,
    )
end

__straightline_data(xl, yl, x, y, exp_fact) =
if (n = length(x)) == 2
    ___straightline_data(xl, yl, x, y, exp_fact)
else
    k, r = divrem(n, 3)
    @assert r == 0 "Malformed data. `straightline_data` either accepts vectors of length 2 or 3k. The provided series has length $n"
    xdata, ydata = fill(NaN, n), fill(NaN, n)
    for i in 1:k
        inds = (3i - 2):(3i - 1)
        xdata[inds], ydata[inds] =
            ___straightline_data(xl, yl, x[inds], y[inds], exp_fact)
    end
    xdata, ydata
end

_straightline_data(::Val{true}, ::Function, ::Function, ::Function, ::Function, args...) =
    __straightline_data(args...)

function _straightline_data(
        ::Val{false},
        xf::Function,
        xinvf::Function,
        yf::Function,
        yinvf::Function,
        xl,
        yl,
        x,
        y,
        exp_fact,
    )
    xdata, ydata = __straightline_data(xf.(xl), yf.(yl), xf.(x), yf.(y), exp_fact)
    return xinvf.(xdata), yinvf.(ydata)
end

function straightline_data(series, expansion_factor = 1)
    sp = series[:subplot]
    xl, yl = (xlims(sp), ylims(sp))

    # handle axes scales
    xf, xinvf, xnoop = scale_inverse_scale_func(sp[:xaxis][:scale])
    yf, yinvf, ynoop = scale_inverse_scale_func(sp[:yaxis][:scale])

    return _straightline_data(
        Val(xnoop && ynoop),
        xf,
        xinvf,
        yf,
        yinvf,
        xl,
        yl,
        series[:x],
        series[:y],
        [-expansion_factor, +expansion_factor],
    )
end

function _shape_data!(::Val{false}, xf::Function, xinvf::Function, x, xl, exp_fact)
    @inbounds for i in eachindex(x)
        if x[i] == -Inf
            x[i] = xinvf(xf(xl[1]) - exp_fact * (xf(xl[2]) - xf(xl[1])))
        elseif x[i] == +Inf
            x[i] = xinvf(xf(xl[2]) + exp_fact * (xf(xl[2]) - xf(xl[1])))
        end
    end
    return x
end

function _shape_data!(::Val{true}, ::Function, ::Function, x, xl, exp_fact)
    @inbounds for i in eachindex(x)
        if x[i] == -Inf
            x[i] = xl[1] - exp_fact * (xl[2] - xl[1])
        elseif x[i] == +Inf
            x[i] = xl[2] + exp_fact * (xl[2] - xl[1])
        end
    end
    return x
end

function shape_data(series, expansion_factor = 1)
    sp = series[:subplot]
    xl, yl = (xlims(sp), ylims(sp))

    # handle axes scales
    xf, xinvf, xnoop = scale_inverse_scale_func(sp[:xaxis][:scale])
    yf, yinvf, ynoop = scale_inverse_scale_func(sp[:yaxis][:scale])

    return (
        _shape_data!(Val(xnoop), xf, xinvf, copy(series[:x]), xl, expansion_factor),
        _shape_data!(Val(ynoop), yf, yinvf, copy(series[:y]), yl, expansion_factor),
    )
end

function _add_triangle!(I::Int, i::Int, j::Int, k::Int, x, y, z, X, Y, Z)
    m = 4(I - 1) + 1
    n = m + 1
    o = m + 2
    p = m + 3
    X[m] = X[p] = x[i]
    Y[m] = Y[p] = y[i]
    Z[m] = Z[p] = z[i]
    X[n] = x[j]
    Y[n] = y[j]
    Z[n] = z[j]
    X[o] = x[k]
    Y[o] = y[k]
    Z[o] = z[k]
    return nothing
end

# plotly triangulates the points itself, the other backends need the triangles
function mesh3d_check_connections(cns)
    cns ≡ nothing &&
        throw(ArgumentError("`mesh3d` needs the triangles as `connections` with this backend, only GR, PythonPlot and plotly find them"))
    return nothing
end

function mesh3d_triangles(x, y, z, cns::Tuple{Array, Array, Array})
    ci, cj, ck = cns
    length(ci) == length(cj) == length(ck) ||
        throw(ArgumentError("Argument connections must consist of equally sized arrays."))
    X = zeros(eltype(x), 4length(ci))
    Y = zeros(eltype(y), 4length(cj))
    Z = zeros(eltype(z), 4length(ck))
    @inbounds for I in eachindex(ci)  # connections are 0-based
        _add_triangle!(I, ci[I] + 1, cj[I] + 1, ck[I] + 1, x, y, z, X, Y, Z)
    end
    return X, Y, Z
end

# without `connections` the order of the faces is unknown, so a value can only belong to a vertex
mesh3d_by_vertex(series, nfaces) =
    (z = series[:fill_z]) ≢ nothing && length(z) == length(series[:x]) &&
    (series[:connections] ≡ nothing || length(z) != nfaces)

# for the backends which fill a face with a single color: it takes the mean of its vertices
function mesh3d_flat_series(series, cns)
    faces = cns isa Tuple ? [c .+ 1 for c in zip(cns...)] : cns  # the tuple is 0-based
    mesh3d_by_vertex(series, length(faces)) || return series
    z, attrs = series[:fill_z], copy(series.plotattributes)
    attrs[:fill_z] = [sum(n -> z[n], f) / length(f) for f in faces]
    return Series(attrs)
end

# other polygons are split into triangles fanning out from their first corner
mesh3d_triangles(x, y, z, cns::AbstractVector{<:NTuple{N, Integer}}) where {N} =
    mesh3d_triangles(x, y, z, [Int.((c[1], c[n], c[n + 1])) for c in cns for n in 2:(N - 1)])

function mesh3d_triangles(x, y, z, cns::AbstractVector{NTuple{3, Int}})
    X = zeros(eltype(x), 4length(cns))
    Y = zeros(eltype(y), 4length(cns))
    Z = zeros(eltype(z), 4length(cns))
    @inbounds for I in eachindex(cns)  # connections are 1-based
        _add_triangle!(I, cns[I]..., x, y, z, X, Y, Z)
    end
    return X, Y, Z
end

texmath2unicode(s::AbstractString, pat = r"\$([^$]+)\$") =
    replace(s, pat => m -> UnicodeFun.to_latex(m[2:(length(m) - 1)]))

_fmt_paragraph(paragraph::AbstractString; kw...) =
    _fmt_paragraph(PipeBuffer(), paragraph, 0; kw...)

function _fmt_paragraph(
        io::IOBuffer,
        remaining_text::AbstractString,
        column_count::Integer;
        fillwidth = 60,
        leadingspaces = 0,
    )
    kw = (; fillwidth, leadingspaces)

    return if (m = match(r"(.*?) (.*)", remaining_text)) isa Nothing
        if column_count + length(remaining_text) ≤ fillwidth
            print(io, remaining_text)
        else
            print(io, '\n', ' '^leadingspaces, remaining_text)
        end
        read(io, String)
    else
        if column_count + length(m[1]) ≤ fillwidth
            print(io, m[1], ' ')
            _fmt_paragraph(io, m[2], column_count + length(m[1]) + 1; kw...)
        else
            print(io, '\n', ' '^leadingspaces, m[1], ' ')
            _fmt_paragraph(io, m[2], leadingspaces; kw...)
        end
    end
end

_argument_description(s::Symbol) =
if s ∈ keys(_arg_desc)
    aliases = if (al = PlotsBase.Commons.aliases(s)) |> length > 0
        " Aliases: " * string(Tuple(al)) * '.'
    else
        ""
    end
    "`$s::$(_arg_desc[s][1])`: $(rstrip(replace(_arg_desc[s][2], '\n' => ' '), '.'))." *
        aliases
else
    ""
end

_document_argument(s::Symbol) =
    _fmt_paragraph(_argument_description(s), leadingspaces = 6 + length(string(s)))

# The following functions implement the guess of the optimal legend position,
# from the data series.
function d_point(x, y, lim, scale)
    p_scaled = (x / scale[1], y / scale[2])
    d = sum(abs2, lim .- p_scaled)
    isnan(d) && return 0.0
    return d
end
# how much the points crowd each corner: bottomleft, bottomright, topleft, topright
# Function barrier because lims are type-unstable
function _legend_corner_scores(xl, yl, plt, weight = 100)
    scale = (maximum(xl) - minimum(xl), maximum(yl) - minimum(yl))
    u = zeros(4)  # faster than tuple
    # quadrants where the points will be tested
    quadrants = (
        ((0.0, 0.25), (0.0, 0.25)),   # bottomleft
        ((0.75, 1.0), (0.0, 0.25)),   # bottomright
        ((0.0, 0.25), (0.75, 1.0)),   # topleft
        ((0.75, 1.0), (0.75, 1.0)),   # topright
    )
    for series in plt.series_list
        x, y = map(k -> (v = series[k]) isa Surface ? vec(v.surf) : v, (:x, :y))  # matrices of a curvilinear grid
        y isa AVec && (y = RecipesBase.cycle(y))
        _add_corner_scores!(u, x, y, xl, yl, scale, quadrants, weight)
    end
    return u
end

# Function barrier: `x` and `y` of a series are untyped, which would dispatch every point dynamically
function _add_corner_scores!(u, x, y, xl, yl, scale, quadrants, weight)
    yoffset = firstindex(y) - firstindex(x)
    for (i, lim) in enumerate(Iterators.product(xl, yl))
        lim = lim ./ scale
        for ix in eachindex(x)
            xi, yi = x[ix], _getvalue(y, ix + yoffset)
            # ignore y points outside quadrant visible quadrant
            xi < xl[1] + quadrants[i][1][1] * (xl[2] - xl[1]) && continue
            xi > xl[1] + quadrants[i][1][2] * (xl[2] - xl[1]) && continue
            yi < yl[1] + quadrants[i][2][1] * (yl[2] - yl[1]) && continue
            yi > yl[1] + quadrants[i][2][2] * (yl[2] - yl[1]) && continue
            u[i] += inv(1 + weight * d_point(xi, yi, lim, scale))
        end
    end
    return nothing
end

function _best_legend_corner(u)
    # return in the preferred order in case of draws
    ibest = findmin(u)[2]
    u[ibest] ≈ u[4] && return :topright
    u[ibest] ≈ u[3] && return :topleft
    u[ibest] ≈ u[2] && return :bottomright
    return :bottomleft
end

"""
Computes the distances of the plot limits to a sample of points at the extremes of
the ranges, and places the legend at the corner where the maximum distance to the limits is found.
"""
function _guess_best_legend_position(lp::Symbol, plt)
    lp ≡ :best || return lp
    # a legend shared by twins keeps clear of the points of all of them, each in its own limits
    sps = plt isa Subplot ? legend_group(plt) : (plt,)
    return _best_legend_corner(sum(sp -> _legend_corner_scores(xlims(sp), ylims(sp), sp), sps))
end

_generate_doclist(attributes) =
    replace(join(sort(collect(attributes)), "\n- "), "_" => "\\_")

# for `PGFPlotsx` together with `UnitfulExt`
function pgfx_sanitize_string end  # COV_EXCL_LINE

function extrema_plus_buffer(v, buffmult = 0.2)
    vmin, vmax = ignorenan_extrema(v)
    vdiff = vmax - vmin
    buffer = vdiff * buffmult
    return vmin - buffer, vmax + buffer
end
