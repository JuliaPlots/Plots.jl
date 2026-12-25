"""
    cornerplot(mat; kw...)
    cornerplot!(mat; kw...)

Draw a scatter plot matrix of the columns of `mat`, with a histogram of each column along the top and right edges. Scatter points are colored by the correlation of the pair.
With `group`, a single color or a vector with one color per row as `markercolor`, the points take those colors instead.

# Keyword arguments
- `compact = false`: show only the lower triangle of scatter plots
- `maxvariables = 30`: error out if `mat` has more columns than this (usually a sign it needs transposing)
- `histpct = 0.1`: fraction of the plot width and height used by the histograms, `0` to leave them out
- `label`: vector with one name per column, used as axis labels (default `["x1", "x2", ...]`)

# Example
```julia
using StatsPlots
cornerplot(randn(100, 3))
cornerplot(randn(100, 3), compact = true)
```
"""
@userplot CornerPlot

recipetype(::Val{:cornerplot}, args...) = CornerPlot(args)

@recipe function f(cp::CornerPlot; compact = false, maxvariables = 30, histpct = 0.1)
    mat = to_corrplot_matrix(cp.args[1])
    C = cor(mat)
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
    n = N + h - k

    labs = column_labels!(plotattributes, ["x$i" for i in 1:N])
    if labs != [""] && length(labs) != N
        error("Number of labels not identical to number of datasets")
    end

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
    foreground_color_border := nothing
    margin --> 1mm
    title_font --> font(11)
    fillcolor --> PlotsBase.fg_color(plotattributes)
    linecolor --> PlotsBase.fg_color(plotattributes)
    grid --> true
    ticks := nothing
    xformatter := x -> ""
    yformatter := y -> ""
    link := :both
    by_cor = color_by_correlation(plotattributes, size(mat, 1))
    grad = cgrad(by_cor ? get(plotattributes, :markercolor, :RdYlBu) : :RdYlBu)

    # figure out good defaults for scatter plot dots:
    pltarea = 1 / (2n)
    nsamples = size(mat, 1)
    markersize --> clamp(pltarea * 800 / sqrt(nsamples), 1, 10)
    markeralpha --> clamp(pltarea * 100 / nsamples^0.42, 0.005, 0.4)

    # histograms in the right column
    for i in 1:N
        (h == 0 || (compact && i == 1)) && continue
        @series begin
            permute := (:x, :y)
            seriestype := :histogram
            subplot := indices[i + h - k, n]
            grid := false
            view(mat, :, i)
        end
    end

    # histograms in the top row
    for j in 1:N
        (h == 0 || (compact && j == N)) && continue
        @series begin
            seriestype := :histogram
            subplot := indices[1, j]
            grid := false
            view(mat, :, j)
        end
    end

    # scatters
    for i in 1:N
        vi = view(mat, :, i)
        for j in 1:N
            # only the lower triangle
            if compact && i ≤ j
                continue
            end

            vj = view(mat, :, j)
            @series begin
                ticks := :auto
                if i == N
                    xformatter := :auto
                    xguide := _cycle(labs, j)
                end
                if j == 1
                    yformatter := :auto
                    yguide := _cycle(labs, i)
                end
                seriestype := :scatter
                subplot := indices[i + h - k, j]
                by_cor && (markercolor := grad[0.5 + 0.5C[i, j]])
                smooth --> true
                markerstrokewidth --> 0
                vj, vi
            end
        end
        # end
    end
end
