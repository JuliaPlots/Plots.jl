"""
    cornerplot(mat; kw...)
    cornerplot!(mat; kw...)

Draw a scatter plot matrix of the columns of `mat`, with a histogram of each column along the top and right edges. Scatter points are colored by the correlation of the pair.
With `group`, a single color or a vector with one color per row as `markercolor`, the points take those colors instead.

# Keyword arguments
- `compact = false`: show only the lower triangle of scatter plots
- `diagonal = false`: put the histograms on the diagonal of a grid of one row and column per variable, instead of
  along the edges. `histpct` has no effect then
- `maxvariables = 30`: error out if `mat` has more columns than this (usually a sign it needs transposing)
- `histpct = 0.1`: fraction of the plot width and height used by the histograms, `0` to leave them out
- `label`: vector with one name per column, used as axis labels (default `["x1", "x2", ...]`)
- `density = false`: draw kernel density estimates instead of the histograms, each scaled to the same height
- `quantiles`: mark these quantiles of each column on its histogram, as `[0.16, 0.5, 0.84]`. A number `n` marks `n`
  evenly spaced ones, and `true` the median
- `seriestype = :scatter`: what the panels of a pair show, also `:density` (contours of the 2D density, `levels` sets
  them) or `:histogram2d`. A tuple draws several in order, as `(:scatter, :density)`
- `upper`: the same for the panels above the diagonal, `seriestype` by default
- `smooth = true`: the regression line of the scatters

# Example
```julia
using Plots, StatsPlots
cornerplot(randn(100, 3))
cornerplot(randn(100, 3), compact = true)
cornerplot(randn(1000, 3), seriestype = (:scatter, :density), density = true, quantiles = [0.16, 0.5, 0.84])
cornerplot(randn(1000, 3), diagonal = true, density = true, seriestype = :density, upper = :scatter)
```
"""
@userplot CornerPlot

recipetype(::Val{:cornerplot}, args...) = CornerPlot(args)

@recipe function f(
        cp::CornerPlot;
        compact = false,
        maxvariables = 30,
        histpct = 0.1,
        density = false,
        quantiles = Float64[],
        diagonal = false,
        upper = nothing,
    )
    mat = coalesce.(to_corrplot_matrix(cp.args[1]), NaN)
    C = cor_complete(mat)
    @assert typeof(mat) <: AbstractMatrix
    N = size(mat, 2)
    if N > maxvariables
        error(
            "Requested to plot $N variables in $(N^2) subplots!  Likely, the first input needs transposing, otherwise increase maxvariables.",
        )
    end

    # k is the number of rows/columns to hide
    k = compact ? 1 : 0

    # h is the number of rows/columns of histograms, n the total number of rows/columns
    h = histpct > 0 ? 1 : 0
    if diagonal
        h = k = 0
    end
    n = N + h - k

    labs = column_labels!(plotattributes, ["x$i" for i in 1:N])
    if labs != [""] && length(labs) != N
        error("Number of labels not identical to number of datasets")
    end
    labs == [""] && (labs = PlotsBase.RecipesBase.cycle(labs))

    # build a grid layout, where the histogram sizes are a fixed percentage, and we
    scatterpcts = ones(n - h) * (1 - histpct) / (n - h)
    # `indices` counts by row
    g = if h == 1
        widths, heights = vcat(scatterpcts, histpct), vcat(histpct, scatterpcts)
        grid(n, n; widths, heights, order = :row)
    else
        grid(n, n; order = :row)
    end
    spidx = 1
    indices = zeros(Int, n, n)
    for i in 1:n, j in 1:n
        isblank = (h == 1 && i == 1 && j == n) || (compact && i > h && j ≤ N - k && j ≥ i + 1 - h)
        g[i, j].attr[:blank] = isblank
        if !isblank
            indices[i, j] = spidx
            spidx += 1
        end
    end
    layout := g

    # some defaults
    legend := false
    foreground_color_border --> nothing
    margin --> 1mm
    title_font --> font(11)
    grid --> true
    ticks --> nothing
    xformatter := x -> ""
    yformatter := y -> ""
    # a diagonal panel shares its x axis with its column, but keeps its own y axis
    link := diagonal ? :x : :both
    by_cor = color_by_correlation(plotattributes, size(mat, 1))
    fg = PlotsBase.fg_color(plotattributes)
    group = get(plotattributes, :idxfilter, nothing)
    # the number of the group gives its lines the color of its points
    i_group = 1
    if group ≢ nothing
        groups = RecipesPipeline._extract_group_attributes(plotattributes[:group], axes(mat, 1)).group_indices
        i_group = findfirst(==(group), groups)
    end
    color = group ≡ nothing ? fg : i_group
    qs = get_quantiles(quantiles)
    types = get(plotattributes, :seriestype, :scatter)
    # the pipeline runs the recipe once per element of a vector, which would repeat the histograms
    types isa AbstractArray &&
        throw(ArgumentError("give `cornerplot` several series types as a tuple, as `seriestype = (:scatter, :density)`"))
    types isa Symbol && (types = (types,))
    if upper ≡ nothing
        upper = types
    elseif upper isa Symbol
        upper = (upper,)
    end
    # the keywords of the densities go only to the series which make one, or they would warn as unused. Those
    # which nothing here takes are left to warn
    edges = density && (diagonal || h == 1)
    panels = :density in types || !compact && :density in upper
    used = (
        ((get(plotattributes, :bandwidth, nothing) isa Tuple ? panels : edges) ? (:bandwidth,) : ())...,
        ((edges || panels) ? (:kernel,) : ())...,
    )
    grad = cgrad(by_cor ? get(plotattributes, :markercolor, :RdYlBu) : :RdYlBu)

    # figure out good defaults for scatter plot dots:
    pltarea = 1 / (2n)
    nsamples = size(mat, 1)
    markersize --> clamp(pltarea * 800 / sqrt(nsamples), 1, 10)
    markeralpha --> clamp(pltarea * 100 / nsamples^0.42, 0.005, 0.4)

    # the histograms on the diagonal, or in the right column and in the top row
    marginals = if diagonal
        [(i, indices[i, i], false) for i in 1:N]
    elseif h == 1
        right = [(i, indices[i + h - k, n], true) for i in (compact ? 2 : 1):N]
        top = [(j, indices[1, j], false) for j in 1:(N - k)]
        vcat(right, top)
    else
        ()
    end
    wts = get(plotattributes, :weights, nothing)
    # a row holds a value per group, and a tuple is the `bandwidth` of the 2D density
    keys = filter(k -> !(get(plotattributes, k, ()) isa Tuple), (:bandwidth, :kernel))
    kde_kw = (; (k => PlotsBase.Commons._getvalue(plotattributes[k], i_group) for k in keys)...)
    for (i, sp, flip) in marginals
        v = view(mat, :, i)
        # densities and quantiles are computed here, from the rows of the group
        if density || !isempty(qs)
            ok = [r for r in (group ≡ nothing ? eachindex(v) : group) if isfinite(v[r])]
            sample, w = v[ok], wts ≡ nothing ? nothing : wts[ok]
        end
        @series begin
            flip && (permute := (:x, :y))
            subplot := sp
            grid := false
            if diagonal && i == N
                xticks := :auto
                xformatter := :auto
                xguide := PlotsBase.Commons._getvalue(labs, i)
            end
            foreach(k -> delete!(plotattributes, k), used)
            if density
                d, at = violin_coords(sample; trim = true, wts = w, kde_kw...)
                seriestype := :path
                linecolor --> color
                idxfilter := nothing
                # linked panels of densities would flatten all but the narrowest variable
                ylims := (0, 1.05)
                at, d ./ maximum(d)
            else
                seriestype := :histogram
                fillcolor --> fg
                linecolor --> fg
                v
            end
        end
        isempty(qs) && continue
        @series begin
            seriestype := flip ? :hline : :vline
            foreach(k -> delete!(plotattributes, k), used)
            linecolor --> i_group
            linestyle := :dash
            subplot := sp
            idxfilter := nothing
            if diagonal && i == N
                xticks := :auto
                xformatter := :auto
                xguide := PlotsBase.Commons._getvalue(labs, i)
            end
            # or the last series of the panel sets the limits back
            density && (flip ? (xlims := (0, 1.05)) : (ylims := (0, 1.05)))
            w ≡ nothing ? quantile(sample, qs) : quantile(sample, weights(w), qs)
        end
    end

    # the panels below the histograms
    for i in 1:N
        vi = view(mat, :, i)
        for j in 1:N
            # only the lower triangle
            if compact && i ≤ j
                continue
            end
            if diagonal && i == j
                continue
            end

            vj = view(mat, :, j)
            panel_types = i < j ? upper : types
            for st in panel_types
                @series begin
                    # over the `ticks` above, which the letters win over
                    xticks --> :auto
                    yticks --> :auto
                    zticks --> :auto
                    if i == N
                        xformatter := :auto
                        xguide := PlotsBase.Commons._getvalue(labs, j)
                    end
                    if j == 1
                        yformatter := :auto
                        yguide := PlotsBase.Commons._getvalue(labs, i)
                    end
                    seriestype := st
                    st ≡ :density || foreach(k -> delete!(plotattributes, k), used)
                    subplot := indices[i + h - k, j]
                    if diagonal
                        ylink := [indices[i, c] for c in 1:N if c != i && indices[i, c] > 0]
                    end
                    if st ≡ :scatter
                        by_cor && (markercolor := grad[0.5 + 0.5C[i, j]])
                        # or the other series types of earlier groups would move a group on in the palette
                        length(panel_types) > 1 && group ≢ nothing && (seriescolor --> i_group)
                        fillcolor --> fg
                        linecolor --> fg
                        smooth --> true
                        markerstrokewidth --> 0
                    else
                        smooth := false
                        if st ≡ :density
                            bivariate := true
                            linecolor --> color
                        end
                    end
                    # a later scatter would bring back the colorbar of a heatmap or a contour
                    any(≠(:scatter), (types..., upper...)) && (colorbar --> :none)
                    vj, vi
                end
            end
        end
        # end
    end
end
