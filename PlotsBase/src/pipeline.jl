# RecipesPipeline API

## Warnings

function RecipesPipeline.warn_on_recipe_aliases!(
        plt::Plot,
        plotattributes::AKW,
        recipe_type::Symbol,
        @nospecialize(args)
    )
    pkeys = keys(plotattributes)
    for k in pkeys
        if (dk = get(Commons._keyAliases, k, nothing)) ≢ nothing
            kv = RecipesPipeline.pop_kw!(plotattributes, k)
            dk ∈ pkeys || (plotattributes[dk] = kv)
        end
    end
    return
end

## Grouping

RecipesPipeline.splittable_attribute(plt::Plot, key, val::SeriesAnnotations, len) =
    RecipesPipeline.splittable_attribute(plt, key, val.strs, len)

RecipesPipeline.split_attribute(plt::Plot, key, val::SeriesAnnotations, indices) =
    SeriesAnnotations(
    RecipesPipeline.split_attribute(plt, key, val.strs, indices),
    val.font,
    val.baseshape,
    val.scalefactor,
)

# grouped into a matrix, as by `groupedbar`, each group gets the annotations of its column
RecipesPipeline.groupedvec2mat(x_ind, x, val::SeriesAnnotations, groupby) = permutedims(
    map(eachcol(RecipesPipeline.groupedvec2mat(x_ind, x, val.strs, groupby, text("")))) do strs
        SeriesAnnotations(collect(strs), val.font, val.baseshape, val.scalefactor)
    end,
)

# on a plot which has subplots already, a value goes to the one it titles
function RecipesPipeline.facet_subplots(plt::Plot, labels)
    plt.init || return eachindex(labels), true
    titles = [is_plot_text(sp) ? nothing : sp[:title] for sp in plt.subplots]
    found = indexin(labels, titles)
    all(!isnothing, found) && return Int.(found), false
    n = count(!isnothing, titles)
    all(t -> t ≡ nothing || isempty(t), titles) || throw(
        ArgumentError("`facet` values $(labels[isnothing.(found)]) do not title a subplot of the plot"),
    )
    length(labels) ≤ n ||
        throw(ArgumentError("`facet` has $(length(labels)) values, but the plot has only $n subplot(s)"))
    return eachindex(labels), true
end

## Preprocessing attributes
function RecipesPipeline.preprocess_axis_attrs!(plt::Plot, plotattributes, letter)
    # Fix letter for seriestypes that are x only but data gets passed as y
    treats_y_as_x(get(plotattributes, :seriestype, :path)) && (letter = :x)

    plotattributes[:letter] = letter
    return RecipesPipeline.preprocess_axis_attrs!(plt, plotattributes)
end

# `link` without a letter is the plot attribute, lettering it would hand `:x` to every axis
RecipesPipeline.is_axis_attribute(plt::Plot, attr) =
    attr ≢ :link && Commons.is_axis_attr_noletter(attr)

RecipesPipeline.is_subplot_attribute(plt::Plot, attr) = Commons.is_subplot_attrs(attr) # in src/args.jl

## User recipes

function RecipesPipeline.process_userrecipe!(plt::Plot, kw_list, kw)
    _preprocess_userrecipe(kw)
    warn_on_unsupported_scales(plt, kw)
    # add the plot index
    plt.n += 1
    kw[:series_plotindex] = plt.n
    # the place of the series in its call, as `series_idx` gives it, for the series recipes
    kw[:series_callindex] = plt.n - (isempty(kw_list) ? plt.n : kw_list[1][:series_plotindex]) + 1

    push!(kw_list, kw)
    _add_errorbar_kw(kw_list, kw)
    _add_smooth_kw(kw_list, kw)
    _add_markevery_kw(kw_list, kw)
    return nothing
end

function _preprocess_userrecipe(kw::AKW)
    Commons._add_markershape(kw)

    if get(kw, :permute, default(:permute)) ≢ :none
        l1, l2 = kw[:permute]
        for k in Commons._axis_attrs
            k1 = Commons._attrsymbolcache[l1][k]
            k2 = Commons._attrsymbolcache[l2][k]
            # only what is given, so that the other letter keeps what an earlier series set
            v1, v2 = pop!(kw, k1, missing), pop!(kw, k2, missing)
            v1 ≡ missing || (kw[k2] = v1)
            v2 ≡ missing || (kw[k1] = v2)
        end
        # the formatter and inverse of a type recipe follow its data too
        k1, k2 = get_attr_symbol(l1, :(_formatted)), get_attr_symbol(l2, :(_formatted))
        if haskey(kw, k1) || haskey(kw, k2)
            kw[k1], kw[k2] = get(kw, k2, nothing), get(kw, k1, nothing)
        end
    end
    # map marker_z if it's a Function
    if isa(get(kw, :marker_z, default(:marker_z)), Function)
        # TODO: should this take y and/or z as arguments?
        kw[:marker_z] =
            isa(kw[:z], Nothing) ? map(kw[:marker_z], kw[:x], kw[:y]) :
            map(kw[:marker_z], kw[:x], kw[:y], kw[:z])
    end

    # map line_z if it's a Function
    if isa(get(kw, :line_z, default(:line_z)), Function)
        kw[:line_z] =
            isa(kw[:z], Nothing) ? map(kw[:line_z], kw[:x], kw[:y]) :
            map(kw[:line_z], kw[:x], kw[:y], kw[:z])
    end

    _grid_long_data!(kw)
    return nothing
end

# long data, a value of `z` per row, as the columns of a table, becomes a matrix over the values of `x` and `y`.
# Contours and wireframes of points filling only part of a grid are left to the backend
function _grid_long_data!(kw::AKW)
    st = get(kw, :seriestype, :path)
    st in (:heatmap, :contour, :contourf, :contour3d, :wireframe) || return nothing
    x, y, z = map(k -> get(kw, k, nothing), (:x, :y, :z))
    x isa AVec && y isa AVec && z isa AVec{<:Real} && length(x) == length(y) == length(z) || return nothing
    isgap(v) = v isa AbstractFloat && isnan(v)
    rows = findall(map((a, b) -> !(isgap(a) || isgap(b)), x, y))
    x, y, z = x[rows], y[rows], z[rows]
    # numbers in ascending order, strings as they first appear
    values(v) = eltype(v) <: Real ? sort!(unique(v)) : unique(v)
    xs, ys = values(x), values(y)
    nx, ny = length(xs), length(ys)
    cells = CartesianIndex.(indexin(y, ys), indexin(x, xs))
    if st ≡ :heatmap
        nx * ny <= max(10^7, 10length(z)) || throw(
            ArgumentError("`x` and `y` give a grid of $ny × $nx cells for only $(length(z)) values of `z`"),
        )
        seen = Set{eltype(cells)}()
        for (i, cell) in pairs(cells)
            if cell in seen
                # a date or a category as it was given, not as the number it became
                value(k, v) = haskey(kw, k) ? kw[k].formatter(v) : v
                at = "x = $(value(:x_formatted, x[i])), y = $(value(:y_formatted, y[i]))"
                throw(ArgumentError("`z` has more than one value at $at, aggregate them first"))
            end
            push!(seen, cell)
        end
    else
        nx > 1 && ny > 1 && length(cells) == nx * ny && allunique(cells) || return nothing
    end
    zs = fill(float(eltype(z))(NaN), ny, nx)
    zs[cells] = z
    kw[:x], kw[:y], kw[:z] = xs, ys, Surface(zs)
    return nothing
end

function _add_errorbar_kw(kw_list::Vector{KW}, kw::AKW)
    # handle error bars by creating new recipedata data... these will have
    # the same recipedata index as the recipedata they are copied from
    st = get(kw, :seriestype, :none)
    errors = (:xerror, :yerror, :zerror)
    return if st ∉ errors
        for esym in errors
            # a row gives each series its own, so ask about this series' one
            if slice_arg(get(kw, esym, nothing), series_idx(kw_list, kw)) ≢ nothing
                # we make a copy of the KW and apply an errorbar recipe
                errkw = copy(kw)
                errkw[:seriestype] = esym
                errkw[:label] = ""
                errkw[:primary] = false
                # the ribbon or fill of the data series is not the error bars' one
                errkw[:ribbon] = nothing
                errkw[:fillrange] = nothing
                push!(kw_list, errkw)
            end
        end
    end
end

# the markers of a path with `markevery` are a scatter of every n-th or of the given points, the path keeps its marker
# for the legend
function _add_markevery_kw(kw_list::Vector{KW}, kw::AKW)
    i = series_idx(kw_list, kw)
    (me = slice_arg(get(kw, :markevery, nothing), i)) ≡ nothing && return
    (ms = slice_arg(get(kw, :markershape, :none), i)) ≡ :none && return
    (st = get(kw, :seriestype, :path)) in (:path, :path3d) || return
    n = length(kw[:y])
    idx = me isa Integer ? (1:me:n) : me
    mkw = copy(kw)
    kw[:legend_markershape], kw[:markershape] = ms, :none
    for k in (:x, :y, :z, :marker_z, Commons._segmenting_vector_attributes...)
        (v = get(mkw, k, nothing)) isa AVec && length(v) == n && (mkw[k] = v[idx])
    end
    merge!(mkw, KW(:seriestype => st ≡ :path ? :scatter : :scatter3d, :label => "", :primary => false))
    merge!(mkw, KW(:fillrange => nothing, :ribbon => nothing, :markevery => nothing, :series_annotations => nothing))
    return push!(kw_list, mkw)
end

function _add_smooth_kw(kw_list::Vector{KW}, kw::AKW)
    # handle smoothing by adding a new series, fitted by its recipe once its axes are known
    smooth = slice_arg(get(kw, :smooth, false), series_idx(kw_list, kw))
    return if smooth isa Function || smooth
        push!(
            kw_list,
            merge(
                copy(kw),
                KW(
                    :seriestype => :smooth,
                    :fillrange => nothing,
                    :marker_z => nothing,
                    :markershape => :none,
                    :label => "",
                    :primary => false,
                ),
            ),
        )
    end
end

RecipesPipeline.get_axis_limits(plt::Plot, letter) = axis_limits(plt[1], letter, nothing)

# the series types whose `y` holds their points, unlike e.g. a histogram or a `mesh3d`
const _point_seriestypes =
    (:path, :path3d, :scatter, :scatter3d, :shape, :bar, :sticks, :steppre, :stepmid, :steppost)

## Plot recipes

RecipesPipeline.type_alias(::Plot, st) = get(Commons._typeAliases, st, st)

## Plot setup

function RecipesPipeline.plot_setup!(plt::Plot, plotattributes, kw_list)
    given = haskey(plotattributes, :extra_kwargs)  # popped by `_plot_setup`, the plot keeps it
    _plot_setup(plt, plotattributes, kw_list)
    _subplot_setup(plt, plotattributes, kw_list)
    isempty(kw_list) && _extra_kwargs_without_series!(plt, plotattributes, given)
    return nothing
end

# merged, so that a later series or call keeps what an earlier one gave
_merge_extra_kwargs!(attr, key, extra) = attr[key] = merge(attr[key], Dict(pairs(extra)))

# with no series to go through, as in `plot!(pl; kw...)`
function _extra_kwargs_without_series!(plt::Plot, plotattributes::AKW, given::Bool)
    kw = plt[:extra_kwargs]
    plot_extra, sp_extra = if kw isa AbstractDict
        given || return nothing  # a `Dict` from an earlier call is not for every subplot
        get(kw, :plot, KW()), get(kw, :subplot, KW())
    else
        unknown = filter(
            ((k, _),) -> k ∉ Commons._suppress_warnings && ismissing(default(k)), plotattributes,
        )
        kw ≡ :plot ? (unknown, KW()) : kw ≡ :subplot ? (KW(), unknown) : (KW(), KW())
    end
    _merge_extra_kwargs!(plt.attr, :extra_plot_kwargs, plot_extra)
    for (idx, sp) in enumerate(plt.subplots)
        is_plot_text(sp) || get(plotattributes, :subplot, idx) != idx ||
            _merge_extra_kwargs!(sp.attr, :extra_kwargs, sp_extra)
    end
    return nothing
end

# the data of a series pair up point by point, but for bars, whose `x` can be their edges, and for the series types
# of recipes, which give their data their own meaning, as a boxplot of one category for many values
function _check_data_lengths(kw)
    x, y, z = map(k -> get(kw, k, nothing), (:x, :y, :z))
    # a matrix `z` has `x` and `y` along its sides
    x isa AbstractVector && y isa AbstractVector && z isa Union{Nothing, AbstractVector} || return
    st = get(kw, :seriestype, :path)
    get(Commons._typeAliases, st, st) in Commons._all_seriestypes || return
    n = length(y)
    length(x) == n || length(x) == n + 1 && st in (:bar, :barbins, :stepbins, :scatterbins) ||
        throw(ArgumentError("`x` has $(length(x)) values and `y` has $n"))
    z ≡ nothing || length(z) == n || throw(ArgumentError("`z` has $(length(z)) values and `y` has $n"))
    return
end

# named, so that `isa` does not build the type on every call
const _Dates = Union{Dates.TimeType, AbstractArray{<:Dates.TimeType}}

function RecipesPipeline.process_sliced_series_attributes!(::Plot, kw_list)
    foreach(_check_data_lengths, kw_list)
    # determine global extrema
    xe = ye = ze = NaN, NaN
    for kw in kw_list
        xe = ignorenan_min_max(get(kw, :x, nothing), xe)
        ye = ignorenan_min_max(get(kw, :y, nothing), ye)
        ze = ignorenan_min_max(get(kw, :z, nothing), ze)
    end

    # swap errors
    err_inds =
        findall(kw -> get(kw, :seriestype, :path) in (:xerror, :yerror, :zerror), kw_list)
    for ind in err_inds
        if ind > 1 && get(kw_list[ind - 1], :seriestype, :path) ≡ :scatter
            tmp = copy(kw_list[ind])
            kw_list[ind] = copy(kw_list[ind - 1])
            kw_list[ind - 1] = tmp
        end
    end

    for kw in kw_list
        kw[:x_extrema] = xe
        kw[:y_extrema] = ye
        kw[:z_extrema] = ze

        # values given point by point pair with the data, which is 1-based by now
        for (k, v) in kw
            w = v isa Tuple ? map(RecipesPipeline._one_based, v) : RecipesPipeline._one_based(v)
            w ≡ v || (kw[k] = w)
        end

        mz, y = get(kw, :marker_z, nothing), get(kw, :y, nothing)
        # a recipe may turn off the markers of one of its series, which still gets the `marker_z` of the call
        no_markers = get(kw, :markershape, nothing) ≡ :none
        if mz isa AbstractVector && y isa AbstractVector && length(mz) != length(y) && !no_markers
            throw(ArgumentError("`marker_z` has $(length(mz)) values for $(length(y)) points"))
        end

        # these also take one value per segment or shape, so fewer than the points are fine, as is one for no points
        if y isa AbstractVector && get(kw, :seriestype, :path) in _point_seriestypes
            for k in (:line_z, :fill_z)
                v = get(kw, k, nothing)
                if v isa AbstractVector && length(v) > max(length(y), 1)
                    throw(ArgumentError("`$k` has $(length(v)) values for $(length(y)) points"))
                end
            end
        end

        # a missing bound leaves a gap in the fill, as a missing point does in the line
        nan_missing(v) = v isa AbstractArray && Missing <: eltype(v) ? map(x -> ismissing(x) ? NaN : float(x), v) : v
        for k in (:ribbon, :fillrange)
            (v = get(kw, k, nothing)) ≡ nothing && continue
            kw[k] = v isa Union{Tuple, AVec{<:AVec}} ? map(nan_missing, v) : nan_missing(v)
        end
        rib = get(kw, :ribbon, default(:ribbon))
        fr = get(kw, :fillrange, default(:fillrange))
        if fr isa _Dates
            kw[:fillrange] = fr = Dates.value.(fr)
        end
        # map ribbon if it's a Function
        rib isa Function && (kw[:ribbon] = map(rib, kw[:x]))

        # convert a ribbon into a fillrange
        if rib ≢ nothing
            make_fillrange_from_ribbon(kw)
            # # unwrap CyclingAttribute after processing
            rib isa RecipesBase.CyclingAttribute && (kw[:ribbon] = rib.value)
            # map fillrange if it's a Function
        elseif fr ≢ nothing && fr isa Function
            kw[:fillrange] = map(fr, kw[:x])
        end
        _decimate!(kw)
    end
    return nothing
end

_per_point(v) = v isa Union{AbstractArray, AbstractSurface, SeriesAnnotations}
_per_point(v::Tuple) = any(_per_point, v)

# thins a long line to the first, last and extreme points of `n` chunks of it, unless it has values point by point
function _decimate!(kw)
    (dec = get(kw, :decimate, default(:decimate))) ≡ nothing && return
    n, _ = _decimate_args(dec)
    st = get(kw, :seriestype, :path)
    st = get(Commons._typeAliases, st, st)
    x, y = get(kw, :x, nothing), get(kw, :y, nothing)
    st in (:path, :line) && x isa AbstractVector{<:Real} && y isa AbstractVector{<:Real} || return
    # a chunk without gaps keeps at most 6 points, so thinned data is left as it is
    length(y) > 6n && get(kw, :z, nothing) ≡ nothing && get(kw, :markershape, :none) ≡ :none || return
    any(((k, v),) -> k ∉ (:x, :y, :group, :label) && _per_point(v), kw) && return
    letters = get(kw, :permute, default(:permute)) ≡ :none ? (:x, :y) : (:y, :x)
    xshown, yshown = map(l -> _shown(kw[:subplot][get_attr_symbol(l, :axis)]), letters)
    inds = st ≡ :line ? sortperm(x) : eachindex(x)
    edges = _chunk_edges(view(x, inds), n, kw[:subplot][get_attr_symbol(letters[1], :axis)][:scale])
    keep = _decimate_indices(x, y, inds, edges, v -> isfinite(v) && xshown(v), v -> isfinite(v) && yshown(v))
    kw[:x], kw[:y] = x[keep], y[keep]
    return
end

# where `n` chunks of `v` end, of equal length, or of equal width on a log axis for sorted values
function _chunk_edges(v, n, scale)
    if scale in _log_scales && issorted(v) && (i = findfirst(>(0), v)) ≢ nothing
        f, invf = RecipesPipeline.scale_func(scale), RecipesPipeline.inverse_scale_func(scale)
        lo, hi = f(v[i]), f(v[findlast(isfinite, v)])
        return [0; [searchsortedlast(v, invf(lo + c * (hi - lo) / n)) for c in 1:(n - 1)]; length(v)]
    end
    return [div(c * length(v), n) for c in 0:n]
end

# `inds` is cut at `edges`, and those chunks where a gap starts or ends, which keeps every gap
function _decimate_indices(x, y, inds, edges, xok, yok)
    isgap(i) = !(xok(x[i]) && yok(y[i]))
    keep = Int[]
    for c in 1:(length(edges) - 1)
        chunk = view(inds, (edges[c] + 1):edges[c + 1])
        a = firstindex(chunk)
        while a ≤ lastindex(chunk)
            gap = isgap(chunk[a])
            b = something(findnext(i -> isgap(i) != gap, chunk, a), lastindex(chunk) + 1) - 1
            picks = [a, b]
            for (v, ok) in ((x, xok), (y, yok))
                valid = filter(k -> ok(v[chunk[k]]), a:b)
                isempty(valid) && continue
                push!(picks, argmin(k -> v[chunk[k]], valid), argmax(k -> v[chunk[k]], valid))
            end
            append!(keep, view(chunk, unique!(sort!(picks))))
            a = b + 1
        end
    end
    return keep
end

# `decimate` is `n`, or `(n, f)` to reduce the blocks of a heatmap by `f`
function _decimate_args(dec)
    n, f = dec isa Tuple{Any, Any} ? dec : (dec, nothing)
    n isa Integer && !(n isa Bool) && n > 0 ||
        throw(ArgumentError("`decimate` takes a positive number `n`, or `(n, f)`, got `$dec`"))
    return n, f
end

# a heatmap of more than `n` cells per side is drawn as blocks of cells, each in the value `f` gives for it
function _decimate_heatmap!(plotattributes::AKW, sp::Subplot)
    (dec = plotattributes[:decimate]) ≡ nothing && return
    n, f = _decimate_args(dec)
    x, y, z = plotattributes[:x], plotattributes[:y], plotattributes[:z]
    x isa AVec && y isa AVec && z isa Surface && z.surf isa AbstractMatrix{<:Real} && !ispolar(sp) || return
    ny, nx = size(z.surf)
    max(nx, ny) > n || return
    # a value of its own per cell, or a color of its own, as the image recipes give, cannot be shared
    any(k -> plotattributes[k] isa AMat && size(plotattributes[k]) == (ny, nx), (:fillalpha, :seriesalpha)) && return
    (c = plotattributes[:fillcolor]) isa ColorPalette && length(c) == nx * ny && return
    xe, ye = heatmap_edges(x, sp[:xaxis][:scale], y, sp[:yaxis][:scale], (ny, nx))
    logz = sp[:colorbar_scale] in Commons._log_scales
    shown(v) = !isnan(v) && (!logz || v > 0)
    f ≡ nothing && (f = _farthest_from_median(filter(shown, vec(z.surf))))
    kx, ky = cld(nx, n), cld(ny, n)
    zs = _reduce_blocks(f, shown, z.surf, ky, kx)
    plotattributes[:x], plotattributes[:y] = [xe[1:kx:nx]; xe[end]], [ye[1:ky:ny]; ye[end]]
    plotattributes[:z] = Surface(zs)
    return
end

# the value farthest from the median of all `vals`, their extremes first, which keeps the color limits
function _farthest_from_median(vals)
    isempty(vals) && return first
    lo, hi = extrema(vals)
    mid = Statistics.median!(vals)
    return v -> argmax(w -> (w == lo || w == hi, abs(w - mid)), v)
end

# `f` of the `shown` values of each block of `ky` × `kx` cells, `NaN` for a block without any
function _reduce_blocks(f, shown, z::AbstractMatrix, ky, kx)
    ny, nx = size(z)
    zs = fill(float(eltype(z))(NaN), cld(ny, ky), cld(nx, kx))
    vals = eltype(z)[]
    for J in axes(zs, 2), I in axes(zs, 1)
        empty!(vals)
        for j in ((J - 1) * kx + 1):min(J * kx, nx), i in ((I - 1) * ky + 1):min(I * ky, ny)
            v = z[begin + i - 1, begin + j - 1]
            shown(v) && push!(vals, v)
        end
        isempty(vals) || (zs[I, J] = f(vals))
    end
    return zs
end

# TODO: Should some of this logic be moved to RecipesPipeline ?
function _plot_setup(plt::Plot, plotattributes::AKW, kw_list::Vector{KW})
    # a recipe has taken its own `fontsize` out of its series
    if isempty(kw_list) || any(kw -> haskey(kw, :fontsize), kw_list)
        Fonts._split_fontsize!(plotattributes)
        foreach(kw -> delete!(kw, :fontsize), kw_list)
    end
    # merge in anything meant for the Plot
    for kw in kw_list, (k, v) in kw
        haskey(_plot_defaults, k) && (plotattributes[k] = pop!(kw, k))
    end

    # TODO: init subplots here
    _update_plot_attrs(plt, plotattributes)
    if !plt.init
        plt.o = Base.invokelatest(_create_backend_figure, plt)

        # a grid size with a `:` fits the series in as many rows or columns as needed
        if (l = plt.attr[:layout]) isa NTuple{2, Union{Integer, Colon}} && any(x -> x isa Colon, l)
            n = count(kw -> get(kw, :primary, true) ≢ false, kw_list)
            plt.attr[:layout] = (n, map(x -> x isa Colon ? -1 : x, l)...)
        end
        # create the layout and subplots from the inputs
        plt.layout, plt.subplots, plt.spmap = build_layout(plt.attr)
        for (idx, sp) in enumerate(plt.subplots)
            sp.plt = plt
            sp.attr[:subplot_index] = idx
        end

        plt.init = true
    end

    # handle inset subplots
    if (insets = plt[:inset_subplots]) ≢ nothing
        typeof(insets) <: AVec || (insets = [insets])
        for inset in insets
            parent, bb = is_2tuple(inset) ? inset : (nothing, inset)
            parent = if (P = typeof(parent)) <: Integer
                plt.subplots[parent]
            elseif P == Symbol
                plt.spmap[parent]
            else
                plt.layout
            end
            bb isa NamedTuple && !(parent isa Subplot && issetequal(keys(bb), (:x, :y))) && throw(
                ArgumentError("an inset in data coordinates is given as `(subplot, (x = (x1, x2), y = (y1, y2)))`, got $inset"),
            )
            sp = Subplot(backend(); parent)
            sp.plt = plt
            push!(plt.subplots, sp)
            push!(plt.inset_subplots, sp)
            sp.attr[:relative_bbox] = bb
            sp.attr[:subplot_index] = length(plt.subplots)
        end
    end
    return plt[:inset_subplots] = nothing
end

function _subplot_setup(plt::Plot, plotattributes::AKW, kw_list::Vector{KW})
    # we'll keep a map of subplot to an attribute override dict.
    # Subplot/Axis attributes set by a user/series recipe apply only to the
    # Subplot object which they belong to.
    # TODO: allow matrices to still apply to all subplots
    sp_attrs = Dict{Subplot, Any}()
    # a cell of the grid, as `subplot = (2, 3)`, stands for the subplot in it
    index(s) = s isa NTuple{2, Integer} ? Plots.get_subplot_index(plt, get_subplot(plt, s)) : s
    haskey(plotattributes, :subplot) && (plotattributes[:subplot] = index(plotattributes[:subplot]))
    data_sps = Plots.data_subplots(plt)
    for kw in kw_list
        # get the Subplot object to which the series belongs.
        sps = index(get(kw, :subplot, :auto))
        sps isa Integer && sps > length(plt.subplots) && error(
            "a series asks for subplot $sps, but the plot has only $(length(data_sps)) subplot(s)",
        )
        sps isa Integer && is_plot_text(plt.subplots[sps]) &&
            error("subplot $sps displays the plot title or a plot label")
        sp = get_subplot(
            plt,
            RecipesBase.cycle(makevec(sps ≡ :auto ? data_sps : plt.subplots[sps]))[series_idx(kw_list, kw)],
        )
        kw[:subplot] = sp

        # extract subplot/axis attributes from kw and add to sp_attr
        attr = KW()
        for (k, v) in collect(kw)
            if Commons.is_subplot_attrs(k) || Commons.is_axis_attrs(k)
                v = pop!(kw, k)
                if sps isa AbstractArray && v isa AbstractArray && length(v) == length(sps)
                    v = v[series_idx(kw_list, kw)]
                end
                attr[k] = v
            end
            if Commons.is_axis_attr_noletter(k)
                v = pop!(kw, k)
                if sps isa AbstractArray && v isa AbstractArray && length(v) == length(sps)
                    v = v[series_idx(kw_list, kw)]
                end
                # one given with the letter wins, in whichever order the two come up
                for letter in (:x, :y, :z)
                    get!(attr, get_attr_symbol(letter, k), v)
                end
            end
        end
        for k in (:scale,), letter in (:x, :y, :z)
            # Series recipes may need access to this information
            lk = get_attr_symbol(letter, k)
            haskey(attr, lk) && (kw[lk] = attr[lk])
        end
        # the call names the axes as before `permute`, so only what `kw` swapped applies to them
        if (perm = get(kw, :permute, :none)) ≢ :none
            for letter in perm, k in Commons._axis_attrs
                lk = get_attr_symbol(letter, k)
                haskey(plotattributes, lk) && get!(attr, lk, missing)
            end
        end
        sp_attrs[sp] = attr
    end

    _add_plot_texts!(plt)
    # override subplot/axis args.  `sp_attrs` take precedence
    for (idx, sp) in enumerate(plt.subplots)
        # the plot title and labels take nothing from the call
        attr = if is_plot_text(sp)
            KW()
        elseif !haskey(plotattributes, :subplot) || plotattributes[:subplot] == idx
            merge(plotattributes, get(sp_attrs, sp, KW()))
        else
            get(sp_attrs, sp, KW())
        end
        filter!(a -> a.second ≢ missing, attr)
        Plots._update_subplot_attrs(plt, sp, attr, idx, false)
    end

    # do we need to link any axes together?
    link_axes!(plt.layout, plt[:link])
    return nothing
end

series_idx(kw_list::AVec{KW}, kw::AKW) =
    Int(kw[:series_plotindex]) - Int(kw_list[1][:series_plotindex]) + 1

# the plot title above the layout and the labels below and left of it, each in a subplot of its own
function _add_plot_title!(plt)
    plot_title = plt[:plot_title]
    plot_titleindex = nothing

    if plot_title |> !isempty
        # make new subplot for plot title
        if plt[:plot_titleindex] == 0
            vspan = plt[:plot_titlevspan]
            plt[:plot_titleindex] = _wrap_plot_text!(
                plt, grid(2, 1, heights = (vspan, 1 - vspan)), (1, 1), (2, 1), :title,
            )
        end
        plot_titleindex = _propagate_plot_text!(plt, "plot_title", plt[:plot_titleindex])
    end

    return plot_titleindex
end

function _add_plot_label!(plt, letter::Symbol)
    name = Symbol(:plot_, letter, :label)
    index = nothing
    if !isempty(plt[name])
        indexkey = Symbol(name, :index)
        if plt[indexkey] == 0
            if letter ≡ :x
                vspan = plt[:plot_xlabelvspan]
                g, text_pos, data_pos = grid(2, 1, heights = (1 - vspan, vspan)), (2, 1), (1, 1)
            else
                hspan = plt[:plot_ylabelhspan]
                g, text_pos, data_pos = grid(1, 2, widths = (hspan, 1 - hspan)), (1, 1), (1, 2)
            end
            plt[indexkey] = _wrap_plot_text!(plt, g, text_pos, data_pos, Symbol(letter, :label))
        end
        index = _propagate_plot_text!(plt, string(name), plt[indexkey])
        plt.subplots[index][:titlelocation] = (0.5, 0.5)
    end
    return index
end

# put a subplot for a plot text next to the layout of the plot, and return its index
function _wrap_plot_text!(plt, wrapper, text_pos, data_pos, kind)
    the_layout = plt.layout
    plt.layout = wrapper
    plt.layout.grid[text_pos...] =
        subplot = Subplot(plt.backend, parent = plt.layout[text_pos...])
    plt.layout.grid[data_pos...] = the_layout
    subplot.plt = plt
    subplot.attr[:plot_text] = kind
    subplot[:subplot_index] = last(plt.subplots)[:subplot_index] + 1
    subplot[:framestyle] = :none
    subplot[:margin] = 0px
    subplot[:background_color_inside] = plt[:background_color_outside]
    push!(plt.subplots, subplot)
    return subplot[:subplot_index]
end

# propagate arguments plt[:plot_titleXXX] --> subplot[:titleXXX]
function _propagate_plot_text!(plt, prefix, index)
    subplot = plt.subplots[index]
    for sym in filter(x -> startswith(string(x), prefix), keys(_plot_defaults))
        subplot[Symbol("title", string(sym)[(length(prefix) + 1):end])] = plt[sym]
    end
    return index
end

function _add_plot_texts!(plt)
    _add_plot_title!(plt)
    _add_plot_label!(plt, :x)
    _add_plot_label!(plt, :y)
    return nothing
end

# no padding between a plot title or label and what it is put next to
_force_text_minpad!(::AbstractLayout) = nothing
function _force_text_minpad!(layout::GridLayout)
    foreach(_force_text_minpad!, layout.grid)
    i = findfirst(is_plot_text, layout.grid)
    i ≡ nothing && return nothing
    text = layout.grid[i]
    pads = if (kind = text.attr[:plot_text]) ≡ :title
        top = text.plt.backend isa get(_backendType, :pythonplot, NoneBackend) ? nothing : 0mm
        (nothing, top, nothing, 0mm)
    elseif kind ≡ :xlabel
        (nothing, 0mm, nothing, 0mm)
    else
        (0mm, nothing, 0mm, nothing)
    end
    for child in layout.grid
        child.minpad = Tuple(p ≡ nothing ? m : p for (p, m) in zip(pads, child.minpad))
    end
    return nothing
end

## Series recipes

function RecipesPipeline.slice_series_attributes!(plt::Plot, kw_list, kw)
    sp::Subplot = kw[:subplot]
    # in series attributes given as vector with one element per series,
    # select the value for current series
    # a series made for another one, as error bars or the edges of a graph, may start over
    primary(k) = slice_arg(get(k, :primary, true), series_idx(kw_list, k)) ≢ false
    # counted only for a short row, as it goes over all the series
    nseries() = primary(kw) ? count(primary, kw_list) : 0
    _slice_series_attrs!(kw, plt, sp, series_idx(kw_list, kw), nseries)
    # a vector of labels gives each series of the call its own, but for a single series, which PGFPlotsX labels by segment
    lab = get(kw, :label, nothing)
    if lab isa RecipesBase.CyclingAttribute || lab isa AVec && count(k -> get(k, :primary, true), kw_list) > 1
        kw[:label] = _getvalue(lab, series_idx(kw_list, kw))
    end
    return nothing
end

RecipesPipeline.series_defaults(::Plot) = _series_defaults # in args.jl

RecipesPipeline.is_seriestype_supported(::Plot, st) = is_seriestype_supported(st)

function RecipesPipeline.add_series!(plt::Plot, plotattributes)
    if plotattributes[:seriestype] ≡ :quiver  # drawn by the backend
        quiver_field!(plotattributes)
        plotattributes[:quiver] = quiver_components(plotattributes)
    end
    sp = _prepare_subplot(plt, plotattributes)
    if (perm = plotattributes[:permute]) ≢ :none
        letter1, letter2 = perm
        ms = plotattributes[:markershape]
        if ms ≡ :hline && (perm == (:x, :y) || perm == (:y, :x))
            plotattributes[:markershape] = :vline
        elseif ms ≡ :vline && (perm == (:x, :y) || perm == (:y, :x))
            plotattributes[:markershape] = :hline
        end
        if plotattributes[:seriestype] ≡ :bar # bar calls expand_extrema! in its recipe...
            sp = plotattributes[:subplot]
            sp[get_attr_symbol(letter1, :axis)][:lims],
                sp[get_attr_symbol(letter2, :axis)][:lims] =
                sp[get_attr_symbol(letter2, :axis)][:lims],
                sp[get_attr_symbol(letter1, :axis)][:lims]
        end
        if perm == (:x, :y) || perm == (:y, :x)
            _transpose_grid!(plotattributes)
            _add_permuted_fill(plt, sp, plotattributes)
        end
        plotattributes[letter1], plotattributes[letter2] =
            plotattributes[letter2], plotattributes[letter1]
    end
    _expand_subplot_extrema(sp, plotattributes, plotattributes[:seriestype])
    plotattributes[:seriestype] ≡ :heatmap && _decimate_heatmap!(plotattributes, sp)
    _update_series_attributes!(plotattributes, plt, sp)
    return _add_the_series(plt, sp, plotattributes)
end

# the columns of a matrix `z` run along x and its rows along y, so permuting x and y transposes it
function _transpose_grid!(plotattributes::AKW)
    x, y, z = plotattributes[:x], plotattributes[:y], plotattributes[:z]
    (x isa AVec && y isa AVec && z isa Surface) || return nothing
    # but not for a point per value, as in `surface(vec(X), vec(Y), Z)`
    length(x) == length(y) == length(z.surf) && return nothing
    for key in (:z, :fill_z, :seriesalpha, :fillalpha)
        v = plotattributes[key]
        a = v isa Surface ? v.surf : v
        a isa AbstractMatrix && size(a) == size(z.surf) || continue
        plotattributes[key] = v isa Surface ? Surface(permutedims(a)) : permutedims(a)
    end
    return nothing
end

# the fill of a path is drawn between its y and its fillrange, so once x and y are permuted it is a shape of its own
function _add_permuted_fill(plt::Plot, sp::Subplot, plotattributes::AKW)
    fr = plotattributes[:fillrange]
    (plotattributes[:seriestype] ≡ :path && plotattributes[:z] ≡ nothing) || return nothing
    fr isa Union{Real, AVec{<:Real}, Tuple{Any, Any}} || return nothing
    x, y = plotattributes[:x], plotattributes[:y]
    lo, hi = fr isa Tuple ? fr : (y, fr)
    n = length(y)
    px, py = concatenate_fillrange(x, (_getvalues(lo, 1:n), _getvalues(hi, 1:n)))
    Commons._series_index(plotattributes, sp, twins(sp))  # the fill takes the color of the line
    fill = copy(plotattributes)
    fill[:permute] = :none
    fill[:seriestype] = :shape
    fill[:x], fill[:y] = py, px
    fill[:fillrange] = nothing
    fill[:linewidth] = 0
    fill[:linealpha] = 0
    fill[:markershape] = :none
    fill[:label] = ""
    fill[:primary] = false
    plotattributes[:fillrange] = nothing
    RecipesPipeline.add_series!(plt, fill)
    return nothing
end

# whether a series has anything its subplot or axes take, as set by a series recipe
function _has_subplot_attrs(plotattributes::DefaultsDict)
    for dict in (plotattributes.explicit, plotattributes.defaults), k in keys(dict)
        k ≡ :extra_kwargs && continue
        if haskey(Commons._subplot_defaults, k) || k in Commons._all_axis_attrs ||
                k in Commons._lettered_all_axis_attrs || k in (:x_formatted, :y_formatted, :z_formatted)
            return true
        end
    end
    return false
end

# getting ready to add the series... last update to subplot from anything
# that might have been added during series recipes
function _prepare_subplot(plt::Plot{T}, plotattributes::AKW) where {T}
    st::Symbol = plotattributes[:seriestype]
    sp::Subplot{T} = plotattributes[:subplot]
    sp_idx = Plots.get_subplot_index(plt, sp)
    # `_subplot_setup` has done the rest, so this is only needed for what the series brings, and takes most of its time
    if _has_subplot_attrs(plotattributes)
        Plots._update_subplot_attrs(plt, sp, plotattributes, sp_idx, true)
    end

    st = _override_seriestype_check(plotattributes, st)

    # change to a 3d projection for this subplot?
    if (RecipesPipeline.needs_3d_axes(st) || (st ≡ :quiver && plotattributes[:z] ≢ nothing))
        sp.attr[:projection] = "3d"
    end

    # initialize now that we know the first series type
    if !haskey(sp.attr, :init)
        _initialize_subplot(plt, sp)
        sp.attr[:init] = true
    end
    return sp
end

function _expand_subplot_extrema(sp::Subplot, plotattributes::AKW, st::Symbol)
    # adjust extrema and discrete info
    if st ≡ :image
        xmin, xmax = ignorenan_extrema(plotattributes[:x])
        ymin, ymax = ignorenan_extrema(plotattributes[:y])
        expand_extrema!(sp[:xaxis], (xmin, xmax))
        expand_extrema!(sp[:yaxis], (ymin, ymax))
    elseif st ∉ (:histogram, :bins2d, :histogram2d)
        expand_extrema!(sp, plotattributes)
    end
    # expand for zerolines (axes through origin)
    if sp[:framestyle] in (:origin, :zerolines)
        expand_extrema!(sp[:xaxis], 0.0)
        expand_extrema!(sp[:yaxis], 0.0)
    end
    return nothing
end

function _add_the_series(plt, sp, plotattributes)
    extra_kwargs = warn_on_unsupported_attrs(plt, plotattributes)
    if (kw = plt[:extra_kwargs]) isa AbstractDict
        _merge_extra_kwargs!(plt.attr, :extra_plot_kwargs, get(kw, :plot, KW()))
        _merge_extra_kwargs!(sp.attr, :extra_kwargs, get(kw, :subplot, KW()))
        plotattributes[:extra_kwargs] = get(kw, :series, KW())
    elseif kw ≡ :plot
        _merge_extra_kwargs!(plt.attr, :extra_plot_kwargs, extra_kwargs)
    elseif kw ≡ :subplot
        _merge_extra_kwargs!(sp.attr, :extra_kwargs, extra_kwargs)
    elseif kw ≡ :series
        plotattributes[:extra_kwargs] = extra_kwargs
    else
        throw(ArgumentError("Unsupported type for extra keyword arguments"))
    end
    warn_on_unsupported(plt, plotattributes)
    series = Series(plotattributes)
    push!(plt.series_list, series)
    if (z_order = plotattributes[:z_order]) ≡ :front
        push!(sp.series_list, series)
    elseif z_order ≡ :back
        pushfirst!(sp.series_list, series)
    elseif z_order isa Integer
        insert!(sp.series_list, z_order, series)
    else
        @error "Wrong type $(typeof(z_order)) for attribute z_order"
    end
    _series_added(plt, series)
    return _update_subplot_colorbars(sp, series)
end
