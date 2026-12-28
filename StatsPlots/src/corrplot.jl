"""
    corrplot

This plot type shows the correlation among input variables.
A correlation plot may be produced by a matrix.


A correlation matrix can also be created from the columns of a `DataFrame`
using the [`@df`](@ref) macro like so:

```julia
using Plots, StatsPlots, RDatasets
iris = dataset("datasets", "iris")
@df iris corrplot([:SepalLength :SepalWidth :PetalLength :PetalWidth])
```

The marker color in scatter plots reveals the degree of correlation.
Pass the desired colorgradient to `markercolor`.
With `group`, a single color or a vector with one color per row as `markercolor`, the points take those colors
instead, and there is no `colorbar`. A colorgradient given along with `group` still shows the correlation.

With the default gradient positive correlations are blue, neutral are yellow
and negative are red. In the 2d-histograms, the color gradient shows the frequency
of points in that bin (as usual, controlled by `seriescolor`).

The space around each panel is set by `margin`, or by `left_margin`, `top_margin`, `right_margin`
and `bottom_margin` (`1mm` by default), e.g. `corrplot(M; margin = 0PlotsBase.mm)`.
`colorbar = true` shows the scale of the correlations next to the panels.
"""
@userplot CorrPlot

recipetype(::Val{:corrplot}, args...) = CorrPlot(args)

"""
    to_corrplot_matrix(mat)

Transforms the input into a correlation plot matrix.
Meant to be overloaded by other types!
"""
to_corrplot_matrix(x) = x
to_corrplot_matrix(x::AbstractVector{<:AbstractVector}) = reduce(hcat, x)

function update_ticks_guides(d::KW, labs, i, j, n)
    # d[:title]  = (i==1 ? PlotsBase.Commons._getvalue(labs,j) : "")
    # d[:xticks] = (i==n)
    d[:xguide] = (i == n ? PlotsBase.Commons._getvalue(labs, j) : "")
    # d[:yticks] = (j==1)
    return d[:yguide] = (j == 1 ? PlotsBase.Commons._getvalue(labs, i) : "")
end

is_single_color(color) = color isa Union{PlotsBase.Colorant, AbstractString}
# a name of both a color and a gradient stays a gradient
is_single_color(name::Symbol) = name ≢ :default && !PlotsBase.PlotUtils.is_colorscheme(name)

# whether the scatters are colored by correlation, rather than by `group`, one color or a color per point
function color_by_correlation(plotattributes, nrows)
    color = get(plotattributes, :markercolor, nothing)
    group = get(plotattributes, :idxfilter, nothing)
    is_single_color(color) && return false
    color isa AbstractVector && length(color) == (group ≡ nothing ? nrows : length(group)) && return false
    return group ≡ nothing || color ≢ nothing
end

# the correlations over the rows without `NaN`
cor_complete(mat) = cor(mat[vec(all(isfinite, mat; dims = 2)), :])

# the names of the columns: `group` labels each group of series with its own name, which is not one
function column_labels!(plotattributes, default)
    labs = pop!(plotattributes, :label, default)
    return haskey(plotattributes, :idxfilter) && labs isa AbstractString ? default : labs
end

@recipe function f(cp::CorrPlot)
    mat = coalesce.(to_corrplot_matrix(cp.args[1]), NaN)
    n = size(mat, 2)
    C = cor_complete(mat)
    labs = column_labels!(plotattributes, [""])
    labs == [""] && (labs = PlotsBase.RecipesBase.cycle(labs))

    link := :x  # need custom linking for y
    by_cor = color_by_correlation(plotattributes, size(mat, 1))
    # a colorbar asked for goes on a subplot of its own, for the correlations that color the scatters
    cbar = by_cor ? get(plotattributes, :colorbar, false) : false
    if cbar ∈ (false, :none)
        layout := PlotsBase.grid(n, n; order = :row)  # as `indices` counts
    else
        l = PlotsBase.grid(1, 2, widths = [0.9, 0.1])
        l[1, 1] = PlotsBase.grid(n, n; order = :row)
        layout := l
    end
    colorbar := :none
    legend := false
    foreground_color_border --> nothing
    margin --> 1mm
    title_font := font(11)
    linecolor --> PlotsBase.fg_color(plotattributes)
    markeralpha := 0.4
    grad = cgrad(by_cor ? get(plotattributes, :markercolor, :RdYlBu) : :RdYlBu)
    indices = reshape(1:(n^2), n, n)'
    title = get(plotattributes, :title, "")
    title_location = get(plotattributes, :title_location, :center)
    title := ""

    # histograms on the diagonal
    for i in 1:n
        @series begin
            if title |> !isempty && title_location ≡ :left && i == 1
                title := title
            end
            seriestype := :histogram
            fillcolor --> PlotsBase.fg_color(plotattributes)
            subplot := indices[i, i]
            grid := false
            xformatter --> ((i == n) ? :auto : (x -> ""))
            yformatter --> ((i == 1) ? :auto : (y -> ""))
            update_ticks_guides(plotattributes, labs, i, i, n)
            view(mat, :, i)
        end
    end

    # scatters
    for i in 1:n
        ylink := setdiff(vec(indices[i, :]), indices[i, i])
        vi = view(mat, :, i)
        for j in 1:n
            j == i && continue
            vj = view(mat, :, j)
            subplot := indices[i, j]
            update_ticks_guides(plotattributes, labs, i, j, n)
            if i > j
                #below diag... scatter
                @series begin
                    seriestype := :scatter
                    by_cor && (markercolor := grad[0.5 + 0.5C[i, j]])
                    smooth := true
                    markerstrokewidth --> 0
                    xformatter --> ((i == n) ? :auto : (x -> ""))
                    yformatter --> ((j == 1) ? :auto : (y -> ""))
                    vj, vi
                end
            else
                #above diag... hist2d
                @series begin
                    seriestype := get(plotattributes, :seriestype, :histogram2d)
                    if title |> !isempty && i == 1 && (
                            (title_location ≡ :center && j == div(n, 2) + 1) ||
                                (title_location ≡ :right && j == n)
                        )
                        if iseven(n)
                            title_location := :left
                        end
                        title := title
                    end
                    xformatter --> ((i == n) ? :auto : (x -> ""))
                    yformatter --> ((j == 1) ? :auto : (y -> ""))
                    vj, vi
                end
            end
        end
    end

    if cbar ∉ (false, :none)
        @series begin
            subplot := n^2 + 1
            idxfilter := nothing  # `group` would index the single point below
            seriestype := :scatter
            marker_z := [0.0]
            markercolor := grad
            markeralpha := 1
            clims := (-1, 1)
            colorbar := cbar
            colorbar_ticks --> -1:0.5:1
            framestyle := :none
            ticks --> nothing
            [NaN], [NaN]
        end
    end
end
