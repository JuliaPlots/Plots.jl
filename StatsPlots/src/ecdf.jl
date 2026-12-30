# ---------------------------------------------------------------------------
# empirical CDF

@recipe function f(ecdf::StatsBase.ECDF)
    seriestype := :steppost
    legend --> :topleft
    x = [ecdf.sorted_values[1]; ecdf.sorted_values]
    if :weights in propertynames(ecdf) && !isempty(ecdf.weights)
        # support StatsBase versions >v0.32.0
        y = [0; cumsum(ecdf.weights) ./ sum(ecdf.weights)]
    else
        y = range(0, 1; length = length(x))
    end
    x, y
end

"""
    ecdfplot(x; kw...)
    ecdfplot!(x; kw...)
    ecdfplot(x, d::UnivariateDistribution; kw...)

Plot the empirical cumulative distribution function of `x` as a step plot. `x` can be a vector of data or a `StatsBase.ECDF`.

Given a distribution `d`, also draw its CDF and the band in which the ECDF of a sample from `d`, of the size of `x`,
lies. The band is pointwise: at each point it holds with the probability `band`, so the whole curve of such a sample
leaves it more often than that. Weighted data is not supported then.

Without one, `weights` gives the weight of each value.

# Keyword arguments, with a distribution
- `difference = false`: plot the ECDF minus the CDF of `d`
- `band = 0.95`: probability of the band, or `false` for none

# Example
```julia
using Plots, StatsPlots, Distributions
ecdfplot(randn(100))
ecdfplot(randn(100), Normal(); difference = true)
```
"""
@userplot ECDFPlot
recipetype(::Val{:ecdfplot}, args...) = ECDFPlot(args)
@recipe function f(p::ECDFPlot)
    x = p.args[1]
    if length(p.args) > 1 && p.args[2] isa UnivariateDistribution
        refdist := p.args[2]
        if x isa StatsBase.ECDF
            isempty(x.weights) || throw(ArgumentError("ecdfplot cannot compare a weighted ECDF with a distribution"))
            x = x.sorted_values
        end
    end
    x isa StatsBase.ECDF && return x
    seriestype := :ecdf
    x
end

@recipe function f(::Type{Val{:ecdf}}, x, y, z; refdist = nothing, difference = false, band = 0.95)
    legend --> :topleft
    wts = plotattributes[:weights]
    order = sortperm(y)
    refdist === nothing && filter!(i -> !isnan(y[i]), order)  # they would sort last and hold the curve below 1
    sorted = y[order]
    if refdist === nothing
        difference && throw(ArgumentError("`difference = true` needs a distribution, as in `ecdfplot(x, Normal())`"))
    else
        wts === nothing ||
            throw(ArgumentError("ecdfplot cannot compare weighted data with a distribution"))
        any(isnan, y) && throw(ArgumentError("ecdfplot cannot compare NaN values with a distribution"))
        isempty(y) && throw(ArgumentError("ecdfplot needs data to compare with a distribution"))
        N = length(y)
        lo, hi = default_range(refdist, 0.005)
        discrete = refdist isa DiscreteUnivariateDistribution
        lo, hi = min(lo, first(sorted)), max(hi, last(sorted))
        jumps = float.(sorted)
        discrete && append!(jumps, filter(k -> lo ≤ k ≤ hi, only(yz_args(refdist))))
        grid = range(lo, hi; length = 500)
        # each jump gets a point for its left limit too, which is where the ECDF is furthest below the CDF
        points = [tuple.([grid; jumps], false); tuple.(jumps, true)]
        sort!(unique!(points); by = ((t, left),) -> (t, !left))
        t, left = first.(points), last.(points)
        p = clamp.(cdf.(refdist, t) .- (discrete ? left .* pdf.(refdist, t) : 0), 0, 1)
        Fn = @. ifelse(left, searchsortedfirst((sorted,), t) - 1, searchsortedlast((sorted,), t)) / N
        offset = difference ? p : zero(p)

        if band !== false
            0 < band < 1 || throw(ArgumentError("`band` must be a probability between 0 and 1, or `false`"))
            bounds(q) = quantile.(Binomial.(N, p), q) ./ N .- offset
            @series begin
                primary := false
                seriestype := :path
                linewidth := 0
                markershape := :none
                fillrange := bounds((1 + band) / 2)
                fillcolor := :gray
                fillalpha --> 0.25
                x := t
                y := bounds((1 - band) / 2)
                ()
            end
        end
        @series begin
            primary := false
            seriestype := :path
            linecolor := :gray
            markershape := :none
            fillrange := nothing
            x := t
            y := p .- offset
            ()
        end
    end
    if difference
        seriestype := :path
        x := t
        y := Fn .- p
    elseif isempty(sorted)
        seriestype := :steppost
        x := sorted
        y := sorted
    else
        seriestype := :steppost
        x := [sorted[1]; sorted]
        y := wts === nothing ? range(0, 1; length = length(sorted) + 1) : [0; cumsum(wts[order]) ./ sum(wts[order])]
    end
    ()
end
