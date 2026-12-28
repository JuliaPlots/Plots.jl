"""
    grid(args...; kw...)

Create a grid layout for subplots. `args` specify the dimensions, e.g.
`grid(3,2, widths = (0.6,0.4))` creates a grid with three rows and two
columns of different width.
"""
grid(args...; kw...) = GridLayout(args...; kw...)

# padding_w(layout::AbstractLayout) = left_padding(layout) + right_padding(layout)
# padding_h(layout::AbstractLayout) = bottom_padding(layout) + top_padding(layout)
# padding(layout::AbstractLayout) = (padding_w(layout), padding_h(layout))

update_position!(layout::AbstractLayout) = nothing
update_child_bboxes!(
    layout::AbstractLayout,
    minimum_perimeter = [0mm, 0mm, 0mm, 0mm];
    kw...,
) = nothing

# pass these through to the bbox methods if there's no plotarea
Commons.plotarea(layout::AbstractLayout) = bbox(layout)
Commons.plotarea!(layout::AbstractLayout, bb::BoundingBox) = bbox!(layout, bb)

_update_min_padding!(layout::EmptyLayout) = nothing
_update_inset_padding!(layout::EmptyLayout) = nothing

attr(layout::AbstractLayout, k::Symbol) = layout.attr[k]
attr(layout::AbstractLayout, k::Symbol, v) = get(layout.attr, k, v)
attr!(layout::AbstractLayout, v, k::Symbol) = (layout.attr[k] = v)
# hasattr(layout::AbstractLayout, k::Symbol) = haskey(layout.attr, k)

# here's how this works... first we recursively "update the minimum padding" (which
# means to calculate the minimum size needed from the edge of the subplot to plot area)
# for the whole layout tree.  then we can compute the "padding borders" of this
# layout as the biggest padding of the children on the perimeter.  then we need to
# recursively pass those borders back down the tree, one side at a time, but ONLY
# to those perimeter children.

function paddings(args...)
    funcs = (leftpad, toppad, rightpad, bottompad)
    args = length(args) == 1 ? ntuple(i -> first(args), Val(4)) : args
    return map(i -> map(funcs[i], args[i]), Tuple(1:4))
end

compute_minpad(args...) = map(maximum, paddings(args...))

_update_inset_padding!(layout::GridLayout) = map(_update_inset_padding!, layout.grid)
_update_inset_padding!(sp::Subplot) =
    for isp in sp.plt.inset_subplots
    parent(isp) == sp || continue
    _update_min_padding!(isp)
    sp.minpad = max.(sp.minpad, isp.minpad)
end

# the sides given by `padding` replace the measured ones
_fix_padding!(::AbstractLayout) = nothing
function _fix_padding!(sp::Subplot)
    padding = sp[:padding]
    (padding ≡ nothing || is_plot_text(sp) || !is_attr_supported(sp.plt.backend, :padding)) && return nothing
    sp.minpad = map((side, measured) -> get(padding, side, measured), (:left, :top, :right, :bottom), sp.minpad)
    return nothing
end

# leftpad, toppad, rightpad, bottompad
function _update_min_padding!(layout::GridLayout)
    map(_update_min_padding!, layout.grid)
    map(_update_inset_padding!, layout.grid)
    # after the insets, so that a twin axis doesn't widen a fixed side
    foreach(_fix_padding!, layout.grid)
    layout.minpad = compute_minpad(
        layout.grid[:, 1],
        layout.grid[1, :],
        layout.grid[:, end],
        layout.grid[end, :],
    )
    return layout.minpad
end

update_position!(layout::GridLayout) = map(update_position!, layout.grid)

"some lengths are fixed... we have to split up the free space among the list v"
function recompute_lengths(v)
    # dump(v)
    tot = 0pct
    cnt = 0
    for vi in v
        if vi == 0pct
            cnt += 1
        else
            tot += vi
        end
    end
    leftover = 1.0pct - tot
    if cnt > 1 && leftover.value ≤ 0
        error(
            "Not enough length left over in layout!  v = $v, cnt = $cnt, leftover = $leftover",
        )
    end

    return map(x -> x == 0pct ? leftover / cnt : x, v)  # fill in the blanks
end

# the padding of each column and row of a layout, at least that of its parent on the perimeter
function _grid_paddings(layout::GridLayout, minimum_perimeter)
    # create a matrix for each minimum padding direction
    minpad_left, minpad_top, minpad_right, minpad_bottom = paddings(layout.grid)

    # get the max horizontal (left and right) padding over columns,
    # and max vertical (bottom and top) padding over rows
    # TODO: add extra padding here
    pad_left = maximum(minpad_left, dims = 1)
    pad_top = maximum(minpad_top, dims = 2)
    pad_right = maximum(minpad_right, dims = 1)
    pad_bottom = maximum(minpad_bottom, dims = 2)

    # make sure the perimeter match the parent
    pad_left[1] = max(pad_left[1], leftpad(minimum_perimeter))
    pad_top[1] = max(pad_top[1], toppad(minimum_perimeter))
    pad_right[end] = max(pad_right[end], rightpad(minimum_perimeter))
    pad_bottom[end] = max(pad_bottom[end], bottompad(minimum_perimeter))
    return pad_left, pad_top, pad_right, pad_bottom
end

# recursively compute the bounding boxes for the layout and plotarea (relative to canvas!)
function update_child_bboxes!(layout::GridLayout, minimum_perimeter = [0mm, 0mm, 0mm, 0mm])
    nr, nc = size(layout)

    pad_left, pad_top, pad_right, pad_bottom = _grid_paddings(layout, minimum_perimeter)

    # limit the padding in each direction to 95% of the layout, shrinking every pad alike
    if (total_pad_horizontal = sum(pad_left + pad_right)) > (max_pad_horizontal = 0.95width(layout))
        s = max_pad_horizontal / total_pad_horizontal
        pad_left, pad_right, total_pad_horizontal = s * pad_left, s * pad_right, max_pad_horizontal
    end

    if (total_pad_vertical = sum(pad_top + pad_bottom)) > (max_pad_vertical = 0.95height(layout))
        s = max_pad_vertical / total_pad_vertical
        pad_top, pad_bottom, total_pad_vertical = s * pad_top, s * pad_bottom, max_pad_vertical
    end

    # now we can compute the total plot area in each direction
    total_plotarea_horizontal = width(layout) - total_pad_horizontal
    total_plotarea_vertical = height(layout) - total_pad_vertical

    @assert total_plotarea_horizontal > 0mm
    @assert total_plotarea_vertical > 0mm

    # recompute widths/heights
    _fit_plot_title!(layout, total_plotarea_vertical)
    layout.widths = recompute_lengths(layout.widths)
    layout.heights = recompute_lengths(layout.heights)

    # we have all the data we need... lets compute the plot areas and set the bounding boxes
    for r in 1:nr, c in 1:nc
        child = layout[r, c]

        # get the top-left corner of this child... the first one is top-left of the parent (i.e. layout)
        child_left = c == 1 ? left(layout.bbox) : right(layout[r, c - 1].bbox)
        child_top = r == 1 ? top(layout.bbox) : bottom(layout[r - 1, c].bbox)

        # compute plot area
        plotarea_left = child_left + pad_left[c]
        plotarea_top = child_top + pad_top[r]
        plotarea_width = total_plotarea_horizontal * layout.widths[c]
        plotarea_height = total_plotarea_vertical * layout.heights[r]

        bb = BoundingBox(plotarea_left, plotarea_top, plotarea_width, plotarea_height)
        plotarea!(child, bb)

        # compute child bbox
        child_width = pad_left[c] + plotarea_width + pad_right[c]
        child_height = pad_top[r] + plotarea_height + pad_bottom[r]
        bbox!(child, BoundingBox(child_left, child_top, child_width, child_height))

        # this is the minimum perimeter as decided by this child's parent, so that
        # all children on this border have the same value
        min_child_perim = [pad_left[c], pad_top[r], pad_right[c], pad_bottom[r]]
        # recursively update the child's children
        update_child_bboxes!(child, min_child_perim)
    end
    return
end

function _title_subplot(layout::GridLayout)
    sp = first(layout.grid)
    return sp isa Subplot && get(sp.attr, :plot_text, nothing) ≡ :title ? sp : nothing
end

# the height a plot title of several lines or a large font needs, `0mm` when `plot_titlevspan` will do
function _plot_title_height(sp)
    plt = sp.plt
    # PythonPlot makes room for the title as padding
    plt.backend isa get(_backendType, :pythonplot, NoneBackend) && return 0mm
    lines, size = 1 + count('\n', string(sp[:title])), sp[:title_font_size]
    # a title of one line at the default size keeps the strip of `plot_titlevspan`
    size *= get_category_scaling(plt, :fonts)
    lines == 1 && size ≤ _plot_defaults[:plot_title_font_size] && return 0mm
    return (1.3lines - 0.3) * size * get_thickness_scaling(plt) * pt
end

_plot_title_share(sp, needed, available) = max(sp.plt[:plot_titlevspan], min(needed / available, 0.5))

# the strip of the plot title grows with the lines and the font size of the title
function _fit_plot_title!(layout::GridLayout, available)
    (sp = _title_subplot(layout)) ≡ nothing && return nothing
    share = _plot_title_share(sp, _plot_title_height(sp), available)
    layout.heights = [share * pct, (1 - share) * pct]
    return nothing
end

# a top margin wider than the default one also goes above the plot title
function _plot_title_margin(plt)
    isempty(plt[:plot_title]) && return 0mm
    margin = minimum(sp -> sp[:top_margin], filter(!is_plot_text, plt.subplots))
    return max(0mm, margin - Commons._subplot_defaults[:margin])
end

# an inset placed by data coordinates of its parent, `(x = (x1, x2), y = (y1, y2))`
isdatainset(sp) = sp.parent isa Subplot && sp[:relative_bbox] isa NamedTuple

# the part of its parent's plot area an inset covers, data coordinates taken at the current limits
inset_rect(sp) = isdatainset(sp) ? data_rect(sp.parent, sp[:relative_bbox]) : sp[:relative_bbox]

# a value as the number its axis has for it, as for the data of that axis
data_value(axis, v::Real) = v
data_value(axis, v::Dates.TimeType) = Dates.value(v)
data_value(axis, v::Number) = first(Axes.process_limits((v, v), axis))  # a quantity, in the unit of the axis
function data_value(axis, v)
    i = get(axis[:discrete_map], v, nothing)
    isnothing(i) && throw(ArgumentError("$(repr(v)) is not a category of the $(axis[:letter]) axis"))
    return axis[:continuous_values][i]
end

function data_rect(sp, (; x, y))
    (RecipesPipeline.is3d(sp) || ispolar(sp)) &&
        throw(ArgumentError("an inset in data coordinates needs a 2d cartesian parent"))
    function fractions(values, lims, axis)
        f = RecipesPipeline.scale_func(axis[:scale])
        lo, hi = f.(lims)
        v = map(v -> data_value(axis, v), values)
        t = @. (f(v) - lo) / (hi - lo)
        return minmax((axis[:flip] ? 1 .- t : t)...)
    end
    x1, x2 = fractions(x, xlims(sp), sp[:xaxis])
    y1, y2 = fractions(y, ylims(sp), sp[:yaxis])
    return bbox(x1, 1 - y2, x2 - x1, y2 - y1)
end

"""
For each inset (floating) subplot, resolve the relative position
to absolute canvas coordinates, relative to the parent's plotarea.
"""
update_inset_bboxes!(plt::Plot) =
    for sp in plt.inset_subplots
    p_area = Measures.resolve(plotarea(sp.parent), inset_rect(sp))
    plotarea!(sp, p_area)
    # NOTE: `lens` example, `pgfplotsx` for non-regression
    bbox!(
        sp,
        bbox(
            left(p_area) - leftpad(sp),
            top(p_area) - toppad(sp),
            width(p_area) + leftpad(sp) + rightpad(sp),
            height(p_area) + toppad(sp) + bottompad(sp),
        ),
    )
end
# ----------------------------------------------------------------------

calc_num_subplots(layout::AbstractLayout) = get(layout.attr, :blank, false) ? 0 : 1
calc_num_subplots(layout::GridLayout) = sum(map(l -> calc_num_subplots(l), layout.grid))

function compute_gridsize(numplts::Int, nr::Int, nc::Int)
    # figure out how many rows/columns we need
    if nr < 1
        if nc < 1
            nr = round(Int, sqrt(numplts))
            nc = ceil(Int, numplts / nr)
        else
            nr = ceil(Int, numplts / nc)
        end
    else
        nc = ceil(Int, numplts / nr)
    end
    return nr, nc
end

# ----------------------------------------------------------------------
# constructors

# pass the layout arg through
layout_attrs(plotattributes::AKW) = layout_attrs(plotattributes[:layout])

function layout_attrs(plotattributes::AKW, n_override::Integer)
    layout, n = layout_attrs(n_override, get(plotattributes, :layout, n_override))
    if n < n_override
        error(
            "When doing layout, n ($n) < n_override ($(n_override)).  You're probably trying to force existing plots into a layout that doesn't fit them.",
        )
    end
    return layout, n
end

function layout_attrs(n::Integer)
    nr, nc = compute_gridsize(n, -1, -1)
    return GridLayout(nr, nc), n
end

function layout_attrs(sztup::NTuple{2, Integer})
    nr, nc = sztup
    return GridLayout(nr, nc), nr * nc
end

layout_attrs(n_override::Integer, n::Integer) = layout_attrs(n)
layout_attrs(n, sztup::NTuple{2, Integer}) = layout_attrs(sztup)

function layout_attrs(n, sztup::Tuple{Colon, Integer})
    nc = sztup[2]
    nr = ceil(Int, n / nc)
    return GridLayout(nr, nc), n
end

function layout_attrs(n, sztup::Tuple{Integer, Colon})
    nr = sztup[1]
    nc = ceil(Int, n / nr)
    return GridLayout(nr, nc), n
end

function layout_attrs(sztup::NTuple{3, Integer})
    n, nr, nc = sztup
    nr, nc = compute_gridsize(n, nr, nc)
    return GridLayout(nr, nc), n
end

layout_attrs(nt::NamedTuple) = EmptyLayout(; nt...), 1

function layout_attrs(m::AbstractVecOrMat)
    sz = size(m)
    nr = first(sz)
    nc = get(sz, 2, 1)
    gl = GridLayout(nr, nc)
    for ci in CartesianIndices(m)
        gl[ci] = layout_attrs(m[ci])[1]
    end
    return layout_attrs(gl)
end

# recursively get the size of the grid, building on a copy so that the layout given can be used again
layout_attrs(layout::GridLayout) = copy_layout(layout), calc_num_subplots(layout)

function copy_layout(l::GridLayout, parent = l.parent)
    gl = GridLayout(parent, l.minpad, l.bbox, similar(l.grid), copy(l.widths), copy(l.heights), copy(l.attr))
    foreach(i -> gl.grid[i] = copy_layout(l.grid[i], gl), eachindex(l.grid))
    return gl
end
copy_layout(l::EmptyLayout, parent) = EmptyLayout(parent, l.bbox, copy(l.attr))
copy_layout(l, parent) = l

layout_attrs(n_override::Integer, layout::Union{AbstractVecOrMat, GridLayout}) =
    layout_attrs(layout)

# ----------------------------------------------------------------------

function check_layout_order(order)
    Symbol(order) in (:row, :column) && return Symbol(order)
    throw(ArgumentError("the layout order (preference `layout_order`) is `row` or `column`, got `$order`"))
end

# read during precompilation, as `SAVEFIG_OVERWRITE` is
const LAYOUT_ORDER =
    ScopedValue(check_layout_order(Preferences.load_preference(PlotsBase, "layout_order", "row")))

# the cells of a grid, in the order in which its subplots are numbered
function numbered_cells(layout::GridLayout)
    cells = CartesianIndices(layout.grid)
    # the `order` of a grid preempts `LAYOUT_ORDER`, for recipes which count on one
    order = check_layout_order(get(layout.attr, :order, LAYOUT_ORDER[]))
    return order ≡ :column ? cells : permutedims(cells)
end

function build_layout(args...)
    layout, n = layout_attrs(args...)
    return build_layout(layout, n, Array{Plot}(undef, 0))
end

# size of a plain grid of plots which were all given a size, `nothing` otherwise
function grid_plots_size(layout, plts)
    layout isa GridLayout || return nothing
    nr, nc = size(layout)
    all(p -> get(p.attr, :size_given, false) && get(p.attr, :auto_size, nothing) ≡ nothing, plts) || return nothing
    all(layout.grid) do l
        l isa EmptyLayout && get(l.attr, :width, :auto) ≡ :auto && get(l.attr, :height, :auto) ≡ :auto &&
            !get(l.attr, :blank, false)
    end || return nothing
    widths, heights = zeros(Int, nc), zeros(Int, nr)
    for (cell, p) in zip(numbered_cells(layout), plts)
        r, c = Tuple(cell)
        w, h = p[:size]
        widths[c] = max(widths[c], w)
        heights[r] = max(heights[r], h)
    end
    return (sum(widths), sum(heights))
end

# n is the number of subplots...
function build_layout(layout::GridLayout, n::Integer, plts::AVec{Plot})
    subplots = Subplot[]
    spmap = Plots.SubplotMap()
    empty = isempty(plts)
    i = 0
    for cell in numbered_cells(layout)
        r, c = Tuple(cell)
        l = layout[r, c]
        if isa(l, EmptyLayout) && !get(l.attr, :blank, false)
            if empty
                # initialize the inner subplots recursively
                sp = Subplot(backend(), parent = layout)
                layout[r, c] = sp
                push!(subplots, sp)
                spmap[attr(l, :label, gensym())] = sp
                inc = 1
            else
                # build a layout from a list of existing Plot objects
                plt = popfirst!(plts)  # grab the first plot out of the list
                layout[r, c] = plt.layout
                append!(subplots, plt.subplots)
                merge!(spmap, plt.spmap)
                inc = length(plt.subplots)
            end
            if get(l.attr, :width, :auto) ≢ :auto
                layout.widths[c] = attr(l, :width)
            end
            if get(l.attr, :height, :auto) ≢ :auto
                layout.heights[r] = attr(l, :height)
            end
            i += inc
        elseif isa(l, GridLayout)
            # sub-grid
            if get(l.attr, :width, :auto) ≢ :auto
                layout.widths[c] = attr(l, :width)
            end
            if get(l.attr, :height, :auto) ≢ :auto
                layout.heights[r] = attr(l, :height)
            end
            l, sps, m = build_layout(l, n - i, plts)
            append!(subplots, sps)
            merge!(spmap, m)
            i += length(sps)
        elseif isa(l, Subplot) && empty
            error("Subplot exists. Cannot reuse existing layout.  Please make a new one.")
        end
        i ≥ n && break  # only add n subplots
    end

    return layout, subplots, spmap
end

# -------------------------------------------------------------------------

# make all reference the same axis extrema/values.
# merge subplot lists.
function link_axes!(axes::Axis...)
    a1 = axes[1]
    for i in 2:length(axes)
        a2 = axes[i]
        a1[:unit] == a2[:unit] ||
            error("Cannot link axes with different units: $(a1[:unit]) and $(a2[:unit])")
        expand_extrema!(a1, Axes.ignorenan_extrema(a2))
        for k in (:extrema, :discrete_values, :continuous_values, :discrete_map)
            a2[k] = a1[k]
        end

        # make a2's subplot list refer to a1's and add any missing values
        sps2 = a2.sps
        for sp in sps2
            sp in a1.sps || push!(a1.sps, sp)
        end
        a2.sps = a1.sps
    end
    return
end

# the subplot or grid in a cell, through the grids of one cell that composing plots wraps them in,
# and through the grids which put a plot title or label next to it
function unwrap_cell(l)
    while l isa GridLayout
        if any(is_plot_text, l.grid)
            l = l.grid[findfirst(!is_plot_text, l.grid)]
        elseif size(l) == (1, 1)
            l = l[1, 1]
        else
            break
        end
    end
    return l
end

leaf_subplots(l::Subplot) = is_plot_text(l) ? Subplot[] : [l]
leaf_subplots(l::GridLayout) = mapreduce(leaf_subplots, vcat, l.grid; init = Subplot[])
leaf_subplots(l::AbstractLayout) = Subplot[]

# link the axes of the subplots in a row (`:yaxis`) or column (`:xaxis`) of cells. Grids of the same shape filling
# it, as plots with layouts of their own put side by side, have their rows or columns linked across one another
function link_axes!(cells::AbstractVector{AbstractLayout}, axissym::Symbol)
    cells = map(unwrap_cell, cells)
    if length(cells) > 1 && all(l -> l isa GridLayout, cells) && allequal(size.(cells))
        dim = axissym ≡ :yaxis ? 1 : 2
        for k in axes(first(cells).grid, dim)
            link_axes!(mapreduce(l -> vec(selectdim(l.grid, dim, k)), vcat, cells), axissym)
        end
        return
    end
    axs = [sp.attr[axissym] for sp in cells if sp isa Subplot && !is_plot_text(sp)]
    return isempty(axs) || link_axes!(axs...)
end

# don't do anything for most layout types
function link_axes!(l::AbstractLayout, link::Symbol) end  # COV_EXCL_LINE

# process a GridLayout, recursively linking axes according to the link symbol
function link_axes!(layout::GridLayout, link::Symbol)
    nr, nc = size(layout)
    link in (:x, :both) && for c in 1:nc
        link_axes!(layout.grid[:, c], :xaxis)
    end
    link in (:y, :both) && for r in 1:nr
        link_axes!(layout.grid[r, :], :yaxis)
    end
    sps = leaf_subplots(layout)
    link ≡ :square && !isempty(sps) && link_axes!(map(sp -> sp[:xaxis], sps)..., map(sp -> sp[:yaxis], sps)...)
    link ≡ :all && !isempty(sps) && foreach(a -> link_axes!(map(sp -> sp[a], sps)...), (:xaxis, :yaxis))
    return foreach(l -> link_axes!(l, link), layout.grid)
end

# -------------------------------------------------------------------------

function twin(sp, letter)
    plt = sp.plt
    orig_sp = first(plt.subplots)
    for letter in filter(!=(letter), axes_letters(orig_sp, letter))
        ax = orig_sp[get_attr_symbol(letter, :axis)]
        ax[:grid] = false  # disable the grid (overlaps with twin axis)
    end
    plot!(
        plt;
        inset = (sp[:subplot_index], bbox(0, 0, 1, 1)),
        left_margin = orig_sp[:left_margin],
        top_margin = orig_sp[:top_margin],
        right_margin = orig_sp[:right_margin],
        bottom_margin = orig_sp[:bottom_margin],
    )
    twin_sp = last(plt.subplots)
    letters = axes_letters(twin_sp, letter)
    tax, oax = map(l -> twin_sp[get_attr_symbol(l, :axis)], letters)
    tax[:grid] = false
    tax[:showaxis] = false
    tax[:ticks] = :none
    tax[:unitformat] = :nounit
    tax[:unit] = orig_sp[get_attr_symbol(letter, :axis)][:unit]
    oax[:grid] = false
    oax[:mirror] = true
    twin_sp[:background_color_inside] = RGBA{Float64}(0, 0, 0, 0)
    twin_sp[:color_palette] = sp[:color_palette]
    link_axes!(sp[get_attr_symbol(letter, :axis)], tax)
    return twin_sp
end

"""
    twinx(sp)

Adds a new, empty subplot overlaid on top of `sp`, with a mirrored y-axis and linked x-axis.
"""
twinx(sp::Subplot) = twin(sp, :x)
twinx(plt::Plot = current()) = twinx(first(plt))

"""
    twiny(sp)

Adds a new, empty subplot overlaid on top of `sp`, with a mirrored x-axis and linked y-axis.
"""
twiny(sp::Subplot) = twin(sp, :y)
twiny(plt::Plot = current()) = twiny(first(plt))

istwin(sp) = sp.parent isa Subplot && sp[:relative_bbox] == bbox(0, 0, 1, 1)

# a subplot and its twins, which share the plot area and the room for a colorbar
function twins(sp)
    istwin(sp) && (sp = sp.parent)
    return [sp; filter(s -> s.parent ≡ sp && istwin(s), sp.plt.inset_subplots)]
end

# the side opposite an axis, where a box repeats its ticks, holds the axis of a twin
function twin_on_other_side(sp, letter)
    ax = sp[get_attr_symbol(letter, :axis)]
    return any(twins(sp)) do s
        tax = s[get_attr_symbol(letter, :axis)]
        s ≢ sp && tax[:showaxis] && tax[:mirror] ≠ ax[:mirror]
    end
end
