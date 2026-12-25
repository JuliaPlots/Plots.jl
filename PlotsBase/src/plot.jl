struct PlaceHolder end

mutable struct CurrentPlot
    nullableplot::Union{AbstractPlot, Nothing}
end
const CURRENT_PLOT = CurrentPlot(nothing)

isplotnull() = CURRENT_PLOT.nullableplot ≡ nothing

"""
    current()
Returns the Plot object for the current plot
"""
function current()
    isplotnull() && error("No current plot/subplot")
    return CURRENT_PLOT.nullableplot
end
current(plot::AbstractPlot) = (CURRENT_PLOT.nullableplot = plot)

# ---------------------------------------------------------

Base.string(plt::Plot) = "Plot{$(plt.backend) n=$(plt.n)}"

Base.print(io::IO, plt::Plot) = print(io, string(plt))

function Base.show(io::IO, plt::Plot)
    print(io, string(plt))
    sp_ekwargs = getindex.(plt.subplots, :extra_kwargs)
    s_ekwargs = getindex.(plt.series_list, :extra_kwargs)
    (
        isempty(plt[:extra_plot_kwargs]) &&
            all(isempty, sp_ekwargs) &&
            all(isempty, s_ekwargs)
    ) && return
    print(io, "\nCaptured extra kwargs:\n")
    do_show = true
    for (key, value) in plt[:extra_plot_kwargs]
        do_show && println(io, "  Plot:")
        println(io, " "^4, key, ": ", value)
        do_show = false
    end
    do_show = true
    for (i, ekwargs) in enumerate(sp_ekwargs)
        for (key, value) in pairs(ekwargs)
            do_show && println(io, "  SubplotPlot{$i}:")
            println(io, " "^4, key, ": ", value)
            do_show = false
        end
        do_show = true
    end
    for (i, ekwargs) in enumerate(s_ekwargs)
        for (key, value) in pairs(ekwargs)
            do_show && println(io, "  Series{$i}:")
            println(io, " "^4, key, ": ", value)
            do_show = false
        end
        do_show = true
    end
    return
end

getplot(plt::Plot) = plt

# ---------------------------------------------------------

"""
The main plot command. Use `plot` to create a new plot object, and `plot!` to add to an existing one:

```julia
plot(args...; kw...)                  # creates a new plot window, and sets it to be the current
plot!(args...; kw...)                 # adds to the `current`
plot!(plotobj, args...; kw...)        # adds to the plot `plotobj`
```

There are lots of ways to pass in data, and lots of keyword arguments... just try it and it will likely work as expected.
When you pass in matrices, it splits by columns.
To see the list of available attributes, use the `plotattr(attr)`
function, where `attr` is the symbol `:Series`, `:Subplot`, `:Plot`, or `:Axis`.
Pass any attribute to `plotattr` as a String to look up its docstring, e.g., `plotattr("seriestype")`.

# Extended help

## Series attributes
- $(_generate_doclist(Commons._all_series_attrs))

## Axis attributes
Prepend these with the axis letter (x, y or z)
- $(_generate_doclist(Commons._all_axis_attrs))

## Subplot attributes
- $(_generate_doclist(Commons._all_subplot_attrs))

## Plot attributes
- $(_generate_doclist(Commons._all_plot_attrs))
"""
function RecipesBase.plot(args...; kw...)
    @nospecialize
    # this creates a new plot with args/kw and sets it to be the current plot
    plotattributes = KW(kw)
    PlotsBase.Commons.preprocess_attributes!(plotattributes)

    # create an empty Plot then process
    plt = Plot()
    # plt.user_attrs = plotattributes
    return _plot!(plt, plotattributes, args)
end

# build a new plot from existing plots
# note: we split into plt1, plt2 and plts_tail so we can dispatch correctly
plot(
    plt1::Plot,
    plt2::Union{PlaceHolder, Plot},
    plts_tail::Union{PlaceHolder, Plot}...;
    kw...,
) = plot!(deepcopy(plt1), deepcopy(plt2), deepcopy.(plts_tail)...; kw...)

function plot!(
        plt1::Plot,
        plt2::Union{PlaceHolder, Plot},
        plts_tail::Union{PlaceHolder, Plot}...;
        kw...,
    )
    @nospecialize
    plotattributes = KW(kw)
    PlotsBase.Commons.preprocess_attributes!(plotattributes)

    # build our plot vector from the args
    plts = Plot[plt1]
    plt2 isa PlaceHolder || push!(plts, plt2)
    foreach(p -> p isa PlaceHolder || push!(plts, p), plts_tail)
    n = length(plts)

    # a second plot given with `inset` goes into the first one, rather than beside it
    if n == 2 && (inset = pop!(plotattributes, :inset_subplots, nothing)) ≢ nothing
        return _inset_plot!(plt1, deepcopy(plts[2]), inset, plotattributes)
    end

    # compute the layout
    layout = layout_attrs(plotattributes, n)[1]
    grid_size = haskey(plotattributes, :size) ? nothing : grid_plots_size(layout, plts)
    num_sp = sum(length(p.subplots) for p in plts)

    # create a new plot object, with subplot list/map made of existing subplots.
    # note: we create a new backend figure for this new plot object
    # note: all subplots and series "belong" to this new plot...
    plt = Plot()

    # TODO: build the user_attrs dict by creating "Any matrices" for the args of each subplot

    # TODO: replace this with proper processing from a merged user_attrs KW
    # update plot args
    for p in plts
        plt.attr = merge(p.attr, plt.attr)  # plt.attr preempts p.attr (for `twinx`)
        plt.n += p.n
    end
    delete!(plt.attr.explicit, :size)
    # the plots keep their own title and labels, in the subplots they bring along
    for name in (:plot_title, :plot_xlabel, :plot_ylabel), k in (name, Symbol(name, :index))
        delete!(plt.attr.explicit, k)
    end
    plt.attr.defaults[:size] = last(sort(getindex.(plts, :size), by = x -> x[1] * x[2]))
    _update_plot_attrs(plt, plotattributes)
    grid_size ≡ nothing || (plt[:size] = grid_size)

    # pass new plot to the backend
    plt.o = _create_backend_figure(plt)
    plt.init = true

    series_attrs = KW()
    for (k, v) in plotattributes
        Commons.is_series_attrs(k) && (series_attrs[k] = pop!(plotattributes, k))
    end
    # create the layout
    plt.layout, plt.subplots, plt.spmap = build_layout(layout, num_sp, copy(plts))

    # do we need to link any axes together?
    link_axes!(plt.layout, plt[:link])

    # initialize the subplots
    cmdidx = 1
    for (idx, sp) in enumerate(plt.subplots)
        _initialize_subplot(plt, sp)
        serieslist = series_list(sp)
        union!(plt.inset_subplots, sp.plt.inset_subplots)  # the subplots of one plot bring the same insets
        sp.plt = plt
        sp.attr[:subplot_index] = idx
        for series in serieslist
            merge!(series.plotattributes, series_attrs)
            _slice_series_attrs!(series.plotattributes, plt, sp, cmdidx)
            push!(plt.series_list, series)
            _series_added(plt, series)
            cmdidx += 1
        end
    end
    _add_plot_texts!(plt)

    # first apply any args for the subplots
    for (idx, sp) in enumerate(plt.subplots)
        Plots._update_subplot_attrs(
            plt,
            sp,
            is_plot_text(sp) ? KW() : plotattributes,
            idx,
            false,
        )
        if haskey(plotattributes, :color_palette) && !is_plot_text(sp)
            foreach(series -> _recolor_series!(series, sp), series_list(sp))
        end
    end

    # finish up
    current(plt)
    _do_plot_show(plt, get(plotattributes, :show, default(:show)))
    return plt
end

# move the subplot of `src`, with its series and twins, into `plt` as an inset
function _inset_plot!(plt::Plot, src::Plot, inset, plotattributes::AKW)
    sps = filter(sp -> !(sp in src.inset_subplots || is_plot_text(sp)), src.subplots)
    length(sps) == 1 ||
        throw(ArgumentError("only a plot with one subplot can be an inset, got $(length(sps))"))
    sp = only(sps)
    inset isa AbstractVector && throw(ArgumentError("a plot takes one inset, got $inset"))
    # an empty inset, whose place the subplot of `src` takes
    _plot_setup(plt, KW(:inset_subplots => inset), KW[])
    empty_sp = last(plt.subplots)
    sp.parent, sp.attr[:relative_bbox] = empty_sp.parent, empty_sp[:relative_bbox]
    pop!(plt.subplots)
    pop!(plt.inset_subplots)
    moved = [sp; filter(s -> s.parent ≡ sp, src.inset_subplots)]
    for s in moved
        s.plt = plt
        push!(plt.subplots, s)
        s.attr[:subplot_index] = length(plt.subplots)
        push!(plt.inset_subplots, s)  # `sp` first, its twins are placed within it
    end

    series_attrs = KW()
    for (k, v) in plotattributes
        Commons.is_series_attrs(k) && (series_attrs[k] = pop!(plotattributes, k))
    end
    delete!(series_attrs, :subplot)
    _update_plot_attrs(plt, plotattributes)
    _add_plot_texts!(plt)
    Plots._update_subplot_attrs(plt, sp, plotattributes, sp[:subplot_index], false)
    for (i, series) in enumerate(filter(s -> s[:subplot] in moved, src.series_list))
        merge!(series.plotattributes, series_attrs)
        _slice_series_attrs!(series.plotattributes, plt, series[:subplot], i)
        series[:series_plotindex] = (plt.n += 1)
        push!(plt.series_list, series)
        _series_added(plt, series)
    end

    current(plt)
    _do_plot_show(plt, get(plotattributes, :show, default(:show)))
    return plt
end

# this adds to the current plot, or creates a new plot if none are current
function plot!(args...; kw...)
    @nospecialize
    local plt
    try
        plt = current()
    catch
        return plot(args...; kw...)
    end
    return plot!(current(), args...; kw...)
end

# this adds to a specific plot... most plot commands will flow through here
plot(plt::Plot, args...; kw...) = plot!(deepcopy(plt), PlaceHolder(), args...; kw...)

function plot!(plt::Plot, args...; kw...)
    @nospecialize
    plotattributes = KW(kw)
    PlotsBase.Commons.preprocess_attributes!(plotattributes)
    # merge!(plt.user_attrs, plotattributes)
    return _plot!(plt, plotattributes, args)
end

# -------------------------------------------------------------------------------

# this is the core plotting function.  recursively apply recipes to build
# a list of series KW dicts.
# note: at entry, we only have those preprocessed args which were passed in... no default values yet
function _plot!(plt::Plot, plotattributes, args)
    @nospecialize
    RecipesPipeline.recipe_pipeline!(plt, plotattributes, args)
    isempty(args) && _update_series!(plt, plotattributes)
    current(plt)
    _label_df_axes!(plt, args)
    _do_plot_show(plt, plt[:show])
    return plt
end

# names the axes of a plot from `@df`, leaving the labels it already has
function _label_df_axes!(plt::Plot, args)
    axisnames, columns, kwargs = DF.AXIS_NAMES[]
    isempty(axisnames) && return nothing
    # only the plot of the columns themselves, not others which `f` makes, as a `histogram` of one of them
    args isa Tuple{Any} && hasproperty(args[1], :args) && (args = args[1].args)  # a `@userplot`
    args === columns || return nothing
    subplots = filter(!is_plot_text, plt.subplots)
    length(subplots) == 1 || return nothing
    sp = only(subplots)
    sp[:framestyle] in (:none, false) && return nothing  # as `pie`
    # `cols` of several columns, after which the first need not be `x`, as in `andrewsplot`
    any(name -> name isa AbstractArray, axisnames) && return nothing
    perm = isempty(sp.series_list) ? :none : first(sp.series_list)[:permute]
    given = [get(Commons._keyAliases, k, k) for k in keys(kwargs)]
    for (letter, name) in zip((:x, :y, :z), axisnames)
        any(in(given), (:guide, get_attr_symbol(letter, :guide))) && continue  # `xlabel = ""`
        axis = sp[get_attr_symbol(_permuted(letter, perm), :axis)]
        axis[:guide] == "" && (axis[:guide] = string(name))
    end
    return nothing
end

# we're getting ready to display/output.  prep for layout calcs, then update
# the plot object after
function prepare_output(plt::Plot)
    _before_layout_calcs(plt)

    _wh = plt.attr[:size]
    if length(_wh) != 2
        throw(ArgumentError("plot size must have length = 2, got size = $_wh"))
    end
    w, h = _wh

    plt.layout.bbox = BoundingBox(0mm, 0mm, w * px, h * px)

    # One pass down and back up the tree to compute the minimum padding
    # of the children on the perimeter.  This is an backend callback.
    _update_min_padding!(plt.layout)

    _force_text_minpad!(plt.layout)

    # now another pass down, to update the bounding boxes
    update_child_bboxes!(plt.layout)

    # update those bounding boxes of inset subplots
    update_inset_bboxes!(plt)

    # the backend callback, to reposition subplots, etc
    return _update_plot_object(plt)
end

"""
    backend_object(plot)

Returns the backend representation of a Plot object.
Returns `nothing` if the backend does not support this.
"""
function backend_object(plt::Plot)
    prepare_output(plt)
    return plt.o
end

# --------------------------------------------------------------------

"""
Extract a subplot from an existing plot.

# Examples
```julia-repl
julia> p1, p2 = plot(1:2), plot(10:20)
julia> pl = plot(p1, p2)  # plot containing 2 subplots

julia> plot(pl.subplots[1])  # extract 1st subplot as a standalone plot
julia> plot(pl.subplots[2])  # extract 2nd subplot as a standalone plot
```
"""
function plot(sp::Subplot, args...; kw...)
    @nospecialize
    plt = PlotsBase.Plot(sp)
    return plot(plt, PlaceHolder(), PlaceHolder(), args...; kw...)
end

# plot to a Subplot
function plot!(sp::Subplot, args...; kw...)
    @nospecialize
    plt = sp.plt
    return plot!(plt, args...; kw..., subplot = findfirst(isequal(sp), plt.subplots))
end

"account for the size/length/rotation of tick labels"
function tick_padding(sp::Subplot, axis::Axis)
    return if (ticks = get_ticks(sp, axis)) ≡ nothing
        0mm
    else
        vals, labs = ticks
        all(isempty, labs) && return 0mm
        # ptsz = axis[:tick_font].pointsize * pt
        longest_label = maximum(length(lab) for lab in labs)

        # generalize by "rotating" y labels
        rot = axis[:rotation] + (axis[:letter] ≡ :y ? 90 : 0)

        #=
        # we need to compute the size of the ticks generically
        # this means computing the bounding box and then getting the width/height
        labelwidth = 0.8longest_label * ptsz

        # now compute the generalized "height" after rotation as the "opposite+adjacent" of 2 triangles
        hgt = abs(sind(rot)) * labelwidth + abs(cosd(rot)) * ptsz + 1mm
        =#

        # get the height of the rotated label
        text_size(longest_label, axis[:tick_font_size], rot)[2]
    end
end

"""
Set the (left, top, right, bottom) minimum padding around the plot area
to fit ticks, tick labels, guides, colorbars, etc.
"""
function _update_min_padding!(sp::Subplot)
    # TODO: something different when `RecipesPipeline.is3d(sp) == true`
    leftpad = tick_padding(sp, sp[:yaxis]) + sp[:left_margin] + guide_padding(sp[:yaxis])
    toppad = sp[:top_margin] + title_padding(sp)
    rightpad = sp[:right_margin]
    bottompad = tick_padding(sp, sp[:xaxis]) + sp[:bottom_margin] + guide_padding(sp[:xaxis])

    # switch them?
    if sp[:xaxis][:mirror]
        bottompad, toppad = toppad, bottompad
    end
    if sp[:yaxis][:mirror]
        leftpad, rightpad = rightpad, leftpad
    end

    # @show (leftpad, toppad, rightpad, bottompad)
    return sp.minpad = (leftpad, toppad, rightpad, bottompad)
end
