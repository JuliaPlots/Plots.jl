@nospecialize

"""
    scatter(x,y)
    scatter!(x,y)

Make a scatter plot of `y` vs `x`.

# Keyword arguments
- $(_document_argument(:markersize))
- $(_document_argument(:markercolor))
- $(_document_argument(:markershape))
- $(_document_argument(:markeralpha))

# Examples
```julia-repl
julia> scatter([1,2,3],[4,5,6],markersize=[3,4,5],markercolor=[:red,:green,:blue])
julia> scatter([(1,4),(2,5),(3,6)])
```
"""
@shorthands scatter

"""
    bar(x,y)
    bar!(x,y)

Make a bar plot of `y` vs `x`.
If `y` is a named tuple the keys are used as ticklabels.

# Keyword arguments
- $(_document_argument(:bar_position))
- $(_document_argument(:bar_width))
- $(_document_argument(:bar_edges))
- $(_document_argument(:fillrange))
- $(_document_argument(:permute))

# Examples
```julia-repl
julia> bar([1,2,3],[4,5,6],fillcolor=[:red,:green,:blue],fillalpha=[0.2,0.4,0.6])
julia> bar([(1,4),(2,5),(3,6)])
julia> bar((A=5, B=8, C=3, D=5, E=8, F=10, G=3))
```
"""
@shorthands bar

"""
    barh(x,y)
    barh!(x,y)

Make a horizontal bar plot of `y` vs `x`, as `bar` with `permute = (:x, :y)`.
"""
barh(args...; kw...) = bar(args...; permute = (:x, :y), kw...)

"The mutating version of [`barh`](@ref)."
barh!(args...; kw...) = bar!(args...; permute = (:x, :y), kw...)
export barh, barh!

"""
    histogram(x)
    histogram!(x)

Plot a histogram.

# Arguments
- `x`: AbstractVector of values to be binned
- $(_document_argument(:bins))
- `weights`: Vector of weights for the values in `x`, for weighted bin counts
- $(_document_argument(:normalize))
- $(_document_argument(:bar_position))
- $(_document_argument(:bar_width))
- $(_document_argument(:bar_edges))
- $(_document_argument(:permute))

# Example
```julia-repl
julia> histogram([1,2,1,1,4,3,8],bins=0:8)
julia> using StatsBase  # for `weights`
julia> histogram([1,2,1,1,4,3,8],bins=0:8,weights=weights([4,7,3,9,12,2,6]))
```
"""
@shorthands histogram

"""
    barhist(x)
    barhist!(x)

Make a histogram bar plot. See `histogram`.
"""
@shorthands barhist

"""
    stephist(x)
    stephist!(x)

Make a histogram step plot (bin counts are represented using horizontal lines
instead of bars). See `histogram`.
"""
@shorthands stephist

"""
    scatterhist(x)
    scatterhist!(x)

Make a histogram scatter plot (bin counts are represented using points
instead of bars). See `histogram`.
"""
@shorthands scatterhist

"""
    histogram2d(x,y)
    histogram2d!(x,y)

Plot a two-dimensional histogram.

# Arguments
- `bins`: Number of bins (if an `Integer`) or bin edges (if an `AbtractVector`)
- `weights`: Vector of weights for the values in `x`. Each entry of x contributes
             its weight to the height of its bin.

# Example
```julia-repl
julia> histogram2d(randn(10_000),randn(10_000))
```
"""
@shorthands histogram2d

"""
    histogram3d(x, y)
    histogram3d!(x, y)

Plot a two-dimensional histogram as boxes standing on the x-y plane, as tall as their bins.
The boxes are colored by their height when `color` is a gradient. Attributes given as a vector, such as
`fillcolor`, take a value for each bin, running along x first.

# Arguments
- `bins`: Number of bins (if an `Integer`) or bin edges (if an `AbtractVector`)
- `weights`: Vector of weights for the values in `x`. Each entry of x contributes
             its weight to the height of its bin.

# Example
```julia-repl
julia> histogram3d(randn(10_000), randn(10_000), bins = 15, color = :viridis)
```
"""
@shorthands histogram3d

"""
    heatmap(x,y,z)
    heatmap!(x,y,z)

Plot a heatmap of the rectangular array `z`.
Vectors `x`, `y` and `z` of one length, with a value of `z` per cell, as the columns of a table, work too.

# Keyword arguments
- $(_document_argument(:aspect_ratio))

# Example
```julia-repl
julia> heatmap(randn(10,10))
```
"""
@shorthands heatmap
plots_heatmap(args...; kw...) = plot(args...; kw..., seriestype = :plots_heatmap)
plots_heatmap!(args...; kw...) = plot!(args...; kw..., seriestype = :plots_heatmap)

"""
    hexbin(x,y)
    hexbin!(x,y)

Make a hexagonal binning plot (a histogram of the observations `(x[i],y[i])`
with hexagonal bins).

# Arguments
- `bins`: the number of hexagons across `x`, `100` by default, or a tuple of the numbers across `x` and `y`
- $(_document_argument(:weights))
- $(_document_argument(:show_empty_bins))

# Example
```julia-repl
julia> hexbin(randn(10_000), randn(10_000))
```
"""
@shorthands hexbin

"""
    sticks(x,y)
    sticks!(x,y)

Draw a stick plot of `y` vs `x`. `seriestype = :stem` and `:stems` are aliases of `:sticks`.

# Arguments
- $(_document_argument(:fillrange))
- $(_document_argument(:markershape))

# Example
```julia-repl
julia> sticks(1:10)
```
"""
@shorthands sticks

"""
    stem(x,y)
    stem!(x,y)

Draw a stem plot of `y` vs `x`, the same as [`sticks`](@ref).
"""
@shorthands stem

"""
    hline(y)
    hline!(y)

Draw horizontal lines at positions specified by the values in
the AbstractVector `y`, or at a single position for a real `y`.

# Example
```julia-repl
julia> hline([-1,0,2])
julia> hline(0.73)
```
"""
@shorthands hline

"""
    vline(x)
    vline!(x)

Draw vertical lines at positions specified by the values in
the AbstractVector `x`, or at a single position for a real `x`.

# Example
```julia-repl
julia> vline([-1,0,2])
julia> vline(0.73)
```
"""
@shorthands vline


"""
    hspan(y)

Draw a rectangle between the horizontal line at position `y[1]`
and the horizontal line at position `y[2]`. If `length(y) ≥ 4`,
then further rectangles are drawn between `y[3]` and `y[4]`,
`y[5]` and `y[6]`, and so on. If `length(y)` is odd, then the
last entry of `y` is ignored.

# Example
```julia-repl
julia> hspan(1:6)
```
"""
@shorthands hspan

"""
    vspan(x)

Draw a rectangle between the vertical line at position `x[1]`
and the vertical line at position `x[2]`. If `length(x) ≥ 4`,
then further rectangles are drawn between `x[3]` and `x[4]`,
`x[5]` and `x[6]`, and so on. If `length(x)` is odd, then the
last entry of `x` is ignored.

# Example
```julia-repl
julia> vspan(1:6)
```
"""
@shorthands vspan

"""
    ohlc(x,y::Vector{OHLC})
    ohlc!(x,y::Vector{OHLC})

Make open-high-low-close plot. Each entry of y is represented by a vertical
segment extending from the low value to the high value, with short horizontal
segments on the left and right indicating the open and close values, respectively.

# Example
```julia-repl
julia> meanprices = cumsum(randn(100))
julia> y = OHLC[(p+rand(),p+1,p-1,p+rand()) for p in meanprices]
julia> ohlc(y)
```
"""
@shorthands ohlc

"""
    contour(x,y,z)
    contour!(x,y,z)

Draw contour lines of the surface `z`.

# Arguments
- `levels`: Contour levels (if `AbstractVector`) or number of levels (if `Integer`)
- `fill`: Bool. Fill area between contours or draw contours only (false by default)

# Example
```julia-repl
julia> x = y = range(-20, stop = 20, length = 100)
julia> contour(x, y, (x, y) -> x^2 + y^2)
```
"""
@shorthands contour

"An alias for `contour` with fill = true."
@shorthands contourf

"""
    contour3d(x,y,z)
    contour3d!(x,y,z)

Draw the contour lines of the surface `z` at their height in a 3D plot.
"""
@shorthands contour3d

"""
    surface(x,y,z)
    surface!(x,y,z)

Draw a 3D surface plot.

# Example
```julia-repl
julia> using LinearAlgebra
julia> x = y = range(-3, stop = 3, length = 100)
julia> surface(x, y, (x, y) -> sinc(norm([x, y])))
```
"""
@shorthands surface

"""
    wireframe(x,y,z)
    wireframe!(x,y,z)

Draw a 3D wireframe plot.

# Example
```julia-repl
julia> wireframe(1:10,1:10,randn(10,10))
```
"""
@shorthands wireframe

"""
    path3d(x,y,z)
    path3d!(x,y,z)

Plot a 3D path from `(x[1],y[1],z[1])` to `(x[2],y[2],z[2])`,
..., to `(x[end],y[end],z[end])`.

# Example
```julia-repl
julia> path3d([0,1,2,3],[0,1,4,9],[0,1,8,27])
```
"""
@shorthands path3d

"""
    scatter3d(x,y,z)
    scatter3d!(x,y,z)

Make a 3D scatter plot.

# Example
```julia-repl
julia> scatter3d([0,1,2,3],[0,1,4,9],[0,1,8,27])
```
"""
@shorthands scatter3d

"""
    mesh3d(x,y,z)
    mesh3d(x,y,z; connections)

Plot a 3d mesh. On Plotly the triangles can be specified using the connections argument.
`fill_z` takes a value for each face, which colors it from the `fillcolor` gradient.
It can also take a value for each vertex, without `connections` or if their number differs from that of the faces:
Plotly shades between the vertices, the other backends color a face by the mean of its vertices.

# Example
```Julia
x=[0, 1, 2, 0]
y=[0, 0, 1, 2]
z=[0, 2, 0, 1]

i=[0, 0, 0, 1]
j=[1, 2, 3, 2]
k=[2, 3, 1, 3]

plot(x,y,z,seriestype=:mesh3d;connections=(i,j,k))
```
"""
@shorthands mesh3d

"""
    quiver(x,y,quiver=(u,v))
    quiver!(x,y,quiver=(u,v))
    quiver([x, y,] f)
    quiver!([x, y,] f)

Make a quiver (vector field) plot. The `i`th vector extends
from `(x[i],y[i])` to `(x[i] + u[i], y[i] + v[i])`.

A function `f(x, y) = (u, v)` is drawn on the grid of `x` and `y`, by default 11 points across `xlims` and
`ylims`, or -5 to 5, with the longest arrow one grid step long.

# Keyword arguments
- $(_document_argument(:arrow))

# Example
```julia-repl
julia> quiver([1,2,3],[3,2,1],quiver=([1,1,1],[1,2,3]))
julia> quiver((x, y) -> (-y, x))
```
"""
@shorthands quiver
quiver(f::Function; kw...) = quiver(VectorField(f); kw...)
quiver!(f::Function; kw...) = quiver!(VectorField(f); kw...)
quiver!(plt::PlotOrSubplot, f::Function; kw...) = quiver!(plt, VectorField(f); kw...)

"""
    curves(x,y)
    curves!(x,y)

Draw a Bezier curve from `(x[1],y[1])` to `(x[end],y[end])`
with control points `(x[2],y[2]), ..., (x[end-1],y[end]-1)`.

# Keyword arguments
- $(_document_argument(:fillrange))

# Example
```julia-repl
julia> curves([1,2,3,4],[1,1,2,4])
```
"""
@shorthands curves

"""
    pie(x, y)

Plot a pie diagram.

# Example
```julia-repl
x = ["Nerds","Hackers","Scientists"]
y = [0.4,0.35,0.25]
pie(x, y, title="The Julia Community")
```
"""
@shorthands pie

"Plot with seriestype :path3d"
plot3d(args...; kw...) = plot(args...; kw..., seriestype = :path3d)

"The mutating version of [`plot3d`](@ref)."
plot3d!(args...; kw...) = plot!(args...; kw..., seriestype = :path3d)

"Add title to an existing plot"
title!(plt::PlotOrSubplot, s::AbstractString; kw...) = plot!(plt; title = s, kw...)
title!(s::AbstractString; kw...) = plot!(; title = s, kw...)

# the axis keywords given to `xaxis!` or `xgrid!` set that axis only, as `formatter` for `xformatter`
_axis_kw(letter, kw) = map(collect(kw)) do (k, v)
    a = get(Commons._keyAliases, k, k)
    a in Commons._all_axis_attrs && a ∉ Commons._all_plot_attrs ? Symbol(letter, a) => v : k => v  # `link` is the plot's
end

for letter in ("x", "y", "z")
    @eval begin
        """Add $($(letter))label to an existing plot"""
        $(Symbol(letter, :label!))(s::AbstractString; kw...) =
            plot!(; $(Symbol(letter, :label)) = s, kw...)
        $(Symbol(letter, :label!))(plt::PlotOrSubplot, s::AbstractString; kw...) =
            plot!(plt; $(Symbol(letter, :label)) = s, kw...)
        export $(Symbol(letter, :label!))

        """
            $($letter)lims!([plt], low, high; kw...)
            $($letter)lims!([plt], (low, high); kw...)

        Set the $($letter) limits of the current plot, or of `plt`.

        # Examples
        ```julia-repl
        julia> $($letter == "z" ? "plot3d(1:10, 1:10, 1:10)" : "plot(1:10)")
        julia> $($letter)lims!(0, 20)
        ```
        """
        $(Symbol(letter, :lims!))(lims::Tuple; kw...) =
            plot!(; $(Symbol(letter, :lims)) = lims, kw...)
        $(Symbol(letter, :lims!))(xmin::Number, xmax::Number; kw...) =
            plot!(; $(Symbol(letter, :lims)) = (xmin, xmax), kw...)
        $(Symbol(letter, :lims!))(plt::PlotOrSubplot, lims::Tuple{<:Number, <:Number}; kw...) =
            plot!(plt; $(Symbol(letter, :lims)) = lims, kw...)
        $(Symbol(letter, :lims!))(plt::PlotOrSubplot, xmin::Number, xmax::Number; kw...) =
            plot!(plt; $(Symbol(letter, :lims)) = (xmin, xmax), kw...)
        export $(Symbol(letter, :lims!))

        """
            $($letter)ticks!([plt], ticks; kw...)
            $($letter)ticks!([plt], ticks, labels; kw...)

        Set the $($letter) ticks of the current plot, or of `plt`.

        `ticks` takes the values of the `$($letter)ticks` attribute: the positions of the ticks, a tuple of positions
        and labels, `:auto`, `:none` to hide them, or `:native` to let the backend place them. Given `labels`, a vector
        of strings, the ticks at `ticks` are labelled with them.

        # Examples
        ```julia-repl
        julia> $($letter == "z" ? "plot3d(1:10, 1:10, 1:10)" : "plot(1:10)")
        julia> $($letter)ticks!(0:2:10)
        julia> $($letter)ticks!([1, 5, 10], ["one", "five", "ten"])
        ```
        """
        $(Symbol(letter, :ticks!))(v::TicksArgs; kw...) =
            plot!(; $(Symbol(letter, :ticks)) = v, kw...)
        $(Symbol(letter, :ticks!))(
            ticks::AVec,
            labels::AVec{<:AbstractString};
            kw...,
        ) =
            plot!(; $(Symbol(letter, :ticks)) = (ticks, labels), kw...)
        $(Symbol(letter, :ticks!))(plt::PlotOrSubplot, v::TicksArgs; kw...) =
            plot!(plt; $(Symbol(letter, :ticks)) = v, kw...)
        $(Symbol(letter, :ticks!))(
            plt::PlotOrSubplot,
            ticks::AVec,
            labels::AVec{<:AbstractString};
            kw...,
        ) =
            plot!(plt; $(Symbol(letter, :ticks)) = (ticks, labels), kw...)
        export $(Symbol(letter, :ticks!))

        "Flip the current plots' $($letter) axis"
        $(Symbol(letter, :flip!))(flip::Bool = true; kw...) =
            plot!(; $(Symbol(letter, :flip)) = flip, kw...)
        $(Symbol(letter, :flip!))(plt::PlotOrSubplot, flip::Bool = true; kw...) =
            plot!(plt; $(Symbol(letter, :flip)) = flip, kw...)
        export $(Symbol(letter, :flip!))

        "Specify $($letter) axis attributes for an existing plot"
        $(Symbol(letter, :axis!))(args...; kw...) =
            plot!(; $(Symbol(letter, :axis)) = args, _axis_kw($letter, kw)...)
        $(Symbol(letter, :axis!))(plt::PlotOrSubplot, args...; kw...) =
            plot!(plt; $(Symbol(letter, :axis)) = args, _axis_kw($letter, kw)...)
        export $(Symbol(letter, :axis!))

        "Specify $($letter) grid attributes for an existing plot"
        $(Symbol(letter, :grid!))(args...; kw...) =
            plot!(; $(Symbol(letter, :grid)) = args, _axis_kw($letter, kw)...)
        $(Symbol(letter, :grid!))(plt::PlotOrSubplot, args...; kw...) =
            plot!(plt; $(Symbol(letter, :grid)) = args, _axis_kw($letter, kw)...)
        export $(Symbol(letter, :grid!))

        """
            $($letter)error(x, y [, z]; $($letter)error = vals)
            $($letter)error!(x, y [, z]; $($letter)error = vals)

        Create or add a series of $($letter)errorbars at the positions defined by `x`, `y` and `z` with the lengths defined in `vals`.

        Markerstrokecolor will color the whole errorbars if not specified otherwise.
        """
        @shorthands $(Symbol(letter, :error))
    end
end

@doc """
   abline!([plot,] a, b; kwargs...)

Adds ax+b... straight line over the current plot, without changing the axis limits
""" abline!

@doc """
    areaplot([x,] y)
    areaplot!([x,] y)

Draw a stacked area plot of the matrix y, with its first column at the bottom.
`legend_order = :reversed` lists the legend the same way up.
# Examples
```julia-repl
julia> areaplot(1:3, [1 2 3; 7 8 9; 4 5 6], seriescolor = [:red :green :blue], fillalpha = [0.2 0.3 0.4])
```
""" areaplot

@doc """
    lens!([plot,] x, y, inset = (sp_index, bbox(x1, x2, y1, y2)))

Magnify a region of a plot given by `x` and `y`.
`sp_index` is the index of the subplot and `x1`, `x2`, `y1` and `y2` should be between `0` and `1`.
""" lens!
@doc "The mutating version of [`areaplot`](@ref)." areaplot!
@specialize
