# ---------------------------------------------------------------------------
# density

@recipe function f(
        ::Type{Val{:density}},
        x,
        y,
        z;
        trim = false,
        bandwidth = nothing,
        bivariate = false,
        kernel = Normal,
    )
    wts = plotattributes[:weights]
    if !bivariate
        newy, newx = violin_coords(y; trim, wts, bandwidth, kernel)
        x := newx
        y := newy
        seriestype := :path
    else  # the contours of the 2D density of `x` and `y`
        ok = isfinite.(x) .& isfinite.(y)
        if !all(ok)
            x, y = x[ok], y[ok]
            if wts ≢ nothing
                wts = wts[ok]
            end
        end
        kw = bandwidth isa Tuple ? (; bandwidth, kernel) : (; kernel)
        wts ≡ nothing || (kw = (; kw..., weights = weights(wts)))
        k = KernelDensity.kde((x, y); kw...)
        x := k.x
        y := k.y
        z := Surface(permutedims(k.density))
        seriestype := :contour
    end
    ()
end
PlotsBase.@deps density path contour

"""
    density(x)
    density!(x)
    density(x, y)
    density!(x, y)

Make a line plot of a kernel density estimate of x. The smoothness of the density plot is defined from `bandwidth` (real positive number).
Given samples of two variables `x` and `y`, draw the contours of their 2D kernel density estimate.

# Arguments
- `x`: AbstractVector of samples for probability density estimation
- `y`: AbstractVector of samples of a second variable, paired with `x`

# Keyword arguments
- `trim`::Bool: enables cutting off the distribution tails.
- `bandwidth`::Number: a low bandwidth induces under-smoothing, whilst a high bandwidth induces over-smoothing.
  A tuple `(bx, by)` for the 2D density.
- `kernel = Normal`: the kernel, a distribution type such as `Uniform` or `SymTriangularDist`.

# Examples
```julia-repl
julia> density(randn(100), bandwidth = -0.01, trim = false)
output : ERROR: Bandwidth must be positive

julia> density(randn(100), bandwidth = 0.1, trim = false)  # a curve with extremity and under-smoothing
julia> density(randn(100), bandwidth = 10, trim = true)  # a curve without extremity and over-smoothing
```

# Example
```julia-repl
julia> using Plots, StatsPlots
julia> density(randn(100_000))
```
"""
@shorthands density

# samples of two variables give their 2D density, where `seriestype = :density` reads the samples from `y`
density(x::AbstractVector{<:Union{Missing, Real}}, y::AbstractVector{<:Union{Missing, Real}}; kw...) =
    plot(x, y; kw..., seriestype = :density, bivariate = true)
density!(x::AbstractVector{<:Union{Missing, Real}}, y::AbstractVector{<:Union{Missing, Real}}; kw...) =
    plot!(x, y; kw..., seriestype = :density, bivariate = true)
density!(plt::PlotsBase.AbstractPlot, x::AbstractVector{<:Union{Missing, Real}}, y::AbstractVector{<:Union{Missing, Real}}; kw...) =
    plot!(plt, x, y; kw..., seriestype = :density, bivariate = true)

# ---------------------------------------------------------------------------
# cumulative density

@recipe function f(
        ::Type{Val{:cdensity}},
        x,
        y,
        z;
        trim = false,
        npoints = 200,
        bandwidth = nothing,
        kernel = Normal,
    )
    newy, newx =
        violin_coords(y, trim = trim, wts = plotattributes[:weights], bandwidth = bandwidth, kernel = kernel)

    newy = cumsum(float(yi) for yi in newy)
    if !isempty(newy)
        newy ./= newy[end]
    end

    x := newx
    y := newy
    seriestype := :path
    ()
end
PlotsBase.@deps cdensity path

ea_binnumber(y, bin::AbstractVector) =
    error("You cannot specify edge locations for equal area histogram")
ea_binnumber(y, bin::Real) =
    (floor(bin) == bin || error("Only integer or symbol values accepted by bins"); Int(bin))
ea_binnumber(y, bin::Int) = bin
ea_binnumber(y, bin::Symbol) = PlotsBase._auto_binning_nbins((y,), 1, mode = bin)

@recipe function f(::Type{Val{:ea_histogram}}, x, y, z)
    sample = filter(isfinite, y)
    bin = ea_binnumber(sample, plotattributes[:bins])
    bins := quantile(sample, range(0, stop = 1, length = bin + 1))
    normalize := :density
    seriestype := :barhist
    ()
end
PlotsBase.@deps histogram barhist

push!(PlotsBase.Commons._histogram_like, :ea_histogram)

"""
    ea_histogram(x; kw...)
    ea_histogram!(x; kw...)

Make an equal area histogram: the bin edges are the quantiles of `x`, so every bin holds about the same number of samples. The height of each bar is its count divided by its width (`normalize = :density`), so the bars have about the same area.

# Keyword arguments
- `bins = :auto`: the number of bins, an integer or a symbol naming a binning rule such as `:sturges`. A vector of edges is an error.

# Example
```julia
using Plots, StatsPlots
ea_histogram(randn(1000), bins = 20)
```
"""
@shorthands ea_histogram

@recipe function f(::Type{Val{:testhist}}, x, y, z)
    markercolor --> :red
    seriestype := :scatter
    ()
end
@shorthands testhist

# ---------------------------------------------------------------------------
# grouped histogram

"""
    groupedhist(y; kw...)
    groupedhist!(y; kw...)

Make a histogram of `y` split by `group`, drawn as grouped bars. The bin edges are computed from all the values of `y`, so the groups share the same bins.

# Keyword arguments
- `group`: group label for each value of `y`.
- `bins = :auto`: number of bins or binning rule, as for `histogram`.
- `normalize = false`: normalize the histogram, as for `histogram`.
- `weights = nothing`: weight of each value.
- `bar_position = :dodge`: `:stack` stacks the groups instead of drawing them side by side.

# Example
```julia
using Plots, StatsPlots
groupedhist(randn(200), group = repeat(["a", "b"], 100), bar_position = :stack)
```
"""
@userplot GroupedHist

PlotsBase.group_as_matrix(g::GroupedHist) = true  # COV_EXCL_LINE

@recipe function f(p::GroupedHist)
    _, v = grouped_xy(p.args...)
    v = coalesce.(v, NaN)
    group = get(plotattributes, :group, nothing)
    bins = get(plotattributes, :bins, :auto)
    normed = get(plotattributes, :normalize, false)
    weights = get(plotattributes, :weights, nothing)

    # compute edges from ungrouped data, without weights as these are split into columns with `group`
    h = PlotsBase._make_hist((vec(v),), bins; normed, weights = group ≡ nothing ? weights : nothing)
    nbins = length(h.weights)
    edges = h.edges[1]
    bar_width --> mean(map(i -> edges[i + 1] - edges[i], 1:nbins))
    x = map(i -> (edges[i] + edges[i + 1]) / 2, 1:nbins)

    if group ≡ nothing
        y = reshape(h.weights, nbins, 1)
    else
        gb = RecipesPipeline._extract_group_attributes(group)
        labels = getfield(gb, 1)
        ngroups = length(labels)

        # compute weights (frequencies) by group using those edges
        y = fill(NaN, nbins, ngroups)
        for i in 1:ngroups
            # the weights are split into columns like `v`, so the padding of both is dropped with its `NaN`
            w_i = weights == nothing ? nothing : weights[:, i]
            y[:, i] .= PlotsBase._make_hist((v[:, i],), h.edges; normed, weights = w_i).weights
        end
    end

    GroupedBar((x, y))
end

# ---------------------------------------------------------------------------
# Compute binsizes using Wand (1997)'s criterion
# Ported from R code located here https://github.com/cran/KernSmooth/tree/master/R

"Returns optimal histogram edge positions in accordance to Wand (1995)'s criterion'"
PlotsBase.wand_edges(x::AbstractVector, args...) = (
    binwidth = wand_bins(x, args...);
    (minimum(x) - binwidth):binwidth:(maximum(x) + binwidth)
)

"Returns optimal histogram bin widths in accordance to Wand (1995)'s criterion'"
function wand_bins(x, scalest = :minim, gridsize = 401, range_x = extrema(x), t_run = true)
    n = length(x)
    minx, maxx = range_x
    gpoints = range(minx, stop = maxx, length = gridsize)
    gcounts = linbin(x, gpoints; t_run)

    scalest = if scalest ≡ :stdev
        sqrt(var(x))
    elseif scalest ≡ :iqr
        (quantile(x, 3 // 4) - quantile(x, 1 // 4)) / 1.349
    elseif scalest ≡ :minim
        min((quantile(x, 3 // 4) - quantile(x, 1 // 4)) / 1.349, sqrt(var(x)))
    else
        error("scalest must be one of :stdev, :iqr or :minim (default)")
    end

    scalest == 0 && error("scale estimate is zero for input data")
    sx = (x .- mean(x)) ./ scalest
    sa = (minx - mean(x)) / scalest
    sb = (maxx - mean(x)) / scalest

    gpoints = range(sa, stop = sb, length = gridsize)
    gcounts = linbin(sx, gpoints; t_run)

    hpi = begin
        alpha = ((2 / (11 * n))^(1 / 13)) * sqrt(2)
        psi10hat = bkfe(gcounts, 10, alpha, [sa, sb])
        alpha = (-105 * sqrt(2 / pi) / (psi10hat * n))^(1 // 11)
        psi8hat = bkfe(gcounts, 8, alpha, [sa, sb])
        alpha = (15 * sqrt(2 / pi) / (psi8hat * n))^(1 / 9)
        psi6hat = bkfe(gcounts, 6, alpha, [sa, sb])
        alpha = (-3 * sqrt(2 / pi) / (psi6hat * n))^(1 / 7)
        psi4hat = bkfe(gcounts, 4, alpha, [sa, sb])
        alpha = (sqrt(2 / pi) / (psi4hat * n))^(1 / 5)
        psi2hat = bkfe(gcounts, 2, alpha, [sa, sb])
        (6 / (-psi2hat * n))^(1 / 3)
    end

    return scalest * hpi
end

function linbin(X, gpoints; t_run = true)
    n, M = length(X), length(gpoints)

    a, b = gpoints[1], gpoints[M]
    gcnts = zeros(M)
    delta = (b - a) / (M - 1)

    for i in 1:n
        lxi = ((X[i] - a) / delta) + 1
        li = floor(Int, lxi)
        rem = lxi - li

        if 1 ≤ li < M
            gcnts[li] += 1 - rem
            gcnts[li + 1] += rem
        end

        if !t_run
            li < 1 && (gcnts[1] += 1)
            li ≥ M && (gcnts[M] += 1)
        end
    end
    return gcnts
end

"binned kernel function estimator"
function bkfe(gcounts, drv, bandwidth, range_x)
    bandwidth ≤ 0 && error("'bandwidth' must be strictly positive")

    a, b = range_x
    h = bandwidth
    M = length(gcounts)
    gpoints = range(a, stop = b, length = M)

    ## Set the sample size and bin width

    n = sum(gcounts)
    delta = (b - a) / (M - 1)

    ## Obtain kernel weights

    tau = 4 + drv
    L = min(Int(fld(tau * h, delta)), M)

    lvec = 0:L
    arg = lvec .* delta / h

    kappam = pdf.(Normal(), arg) ./ h^(drv + 1)
    hmold0, hmnew = ones(length(arg)), ones(length(arg))
    hmold1 = arg

    if drv ≥ 2
        for i in (2:drv)
            hmnew = arg .* hmold1 .- (i - 1) .* hmold0
            hmold0 = hmold1       # Compute mth degree Hermite polynomial
            hmold1 = hmnew        # by recurrence.
        end
    end
    kappam = hmnew .* kappam

    ## Now combine weights and counts to obtain estimate
    ## we need P ≥ 2L+1L, M: L ≤ M.
    P = nextpow(2, M + L + 1)
    kappam = [kappam; zeros(P - 2 * L - 1); reverse(kappam[2:end])]
    Gcounts = [gcounts; zeros(P - M)]
    kappam = fft(kappam)
    Gcounts = fft(Gcounts)

    return sum(gcounts .* (real(ifft(kappam .* Gcounts)))[1:M]) / (n^2)
end
