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

Plot the empirical cumulative distribution function of `x` as a step plot. `x` can be a vector of data or a `StatsBase.ECDF`.

# Example
```julia
using StatsPlots
ecdfplot(randn(100))
```
"""
@userplot ECDFPlot
recipetype(::Val{:ecdfplot}, args...) = ECDFPlot(args)
@recipe function f(p::ECDFPlot)
    x = p.args[1]
    x isa StatsBase.ECDF && return x
    seriestype := :ecdf
    x
end

@recipe function f(::Type{Val{:ecdf}}, x, y, z)
    seriestype := :steppost
    legend --> :topleft
    sorted = sort(y)
    x := [sorted[1]; sorted]
    y := range(0, 1; length = length(sorted) + 1)
    ()
end
