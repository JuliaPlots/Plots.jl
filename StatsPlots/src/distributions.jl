# pick a nice default x range given a distribution
function default_range(dist::Distribution, alpha = 0.0001)
    qmin, qmax = quantile(dist, alpha), quantile(dist, 1 - alpha)
    # a finite bound is kept unless it lies further from the quantile than the quantiles are apart
    minval = isfinite(minimum(dist)) ? max(minimum(dist), qmin - (qmax - qmin)) : qmin
    maxval = isfinite(maximum(dist)) ? min(maximum(dist), qmax + (qmax - qmin)) : qmax
    return minval, maxval
end

function default_range(m::Distributions.UnivariateMixture, alpha = 0.0001)
    return mapreduce(_minmax, 1:Distributions.ncomponents(m)) do k
        default_range(Distributions.component(m, k), alpha)
    end
end

_minmax((xmin, xmax), (ymin, ymax)) = (min(xmin, ymin), max(xmax, ymax))

yz_args(dist) = default_range(dist)
function yz_args(dist::DiscreteUnivariateDistribution)
    minval, maxval = extrema(dist)
    if isfinite(minval) && isfinite(maxval)  # bounded
        sup = support(dist)
        return sup isa AbstractVector ? (sup,) : ([sup...],)
    else  # unbounded
        return (UnitRange(promote(default_range(dist)...)...),)
    end
end

# this "user recipe" adds a default x vector based on the distribution's μ and σ
@recipe function f(dist::Distribution)
    if dist isa DiscreteUnivariateDistribution
        seriestype --> :sticks
    end
    (dist, yz_args(dist)...)
end

@recipe function f(m::Distributions.UnivariateMixture; components = true)
    if m isa DiscreteUnivariateDistribution
        seriestype --> :sticks
    end
    if components
        func = get(plotattributes, :func, pdf)
        for (k, p) in enumerate(Distributions.probs(m))
            c = Distributions.component(m, k)
            @series begin
                if func in (pdf, cdf)
                    func := (d, x) -> p * func(d, x)
                end
                (c, yz_args(c)...)
            end
        end
    else
        (m, yz_args(m)...)
    end
end

@recipe function f(distvec::AbstractArray{<:Distribution}, yz...)
    for di in distvec
        @series begin
            seriesargs = isempty(yz) ? yz_args(di) : yz
            if di isa DiscreteUnivariateDistribution
                seriestype --> :sticks
            end
            (di, seriesargs...)
        end
    end
end

# this "type recipe" replaces any instance of a distribution with a function mapping xi to yi
@recipe function f(::Type{T}, dist::T; func = pdf) where {T <: Distribution}
    if get(plotattributes, :seriestype, :path) ≡ :density
        seriestype := T <: DiscreteUnivariateDistribution ? :sticks : :path
    end
    xi -> func(dist, xi)
end

#-----------------------------------------------------------------------------
# qqplots

@recipe function f(h::QQPair; qqline = :identity)
    if qqline in (:fit, :quantile, :identity, :R)
        xs = [extrema(h.qx)...]
        if qqline ≡ :identity
            ys = xs
        elseif qqline ≡ :fit
            itc, slp = hcat(fill!(similar(h.qx), 1), h.qx) \ h.qy
            ys = slp .* xs .+ itc
        else # if qqline ≡ :quantile || qqline ≡ :R
            quantx, quanty = quantile(h.qx, [0.25, 0.75]), quantile(h.qy, [0.25, 0.75])
            slp = diff(quanty) ./ diff(quantx)
            ys = quanty .+ slp .* (xs .- quantx)
        end

        @series begin
            primary := false
            seriestype := :path
            xs, ys
        end
    end

    seriestype --> :scatter
    legend --> false
    h.qx, h.qy
end

loc(D::Type{T}, x) where {T <: Distribution} = fit(D, x), x
loc(D, x) = D, x

qqsample(d) = d
function qqsample(v::AbstractArray)
    finite = [x for x in skipmissing(v) if isfinite(x)]
    if isempty(finite)
        throw(ArgumentError("qqplot needs at least one finite value"))
    end
    return finite
end

"""
    qqplot(x, y; kw...)
    qqplot!(x, y; kw...)

Plot the quantiles of `y` against the quantiles of `x`. Each argument can be a data vector or a `Distribution`; a distribution type such as `Normal` as the first argument is fitted to `y` first.

# Keyword arguments
- `qqline = :identity`: reference line to draw, one of `:identity`, `:fit` (least squares), `:quantile` or `:R` (through the quartiles); any other value draws no line

# Example
```julia
using Plots, StatsPlots, Distributions
qqplot(randn(100), randn(100))
qqplot(Normal, randn(100))
```
"""
@userplot QQPlot
recipetype(::Val{:qqplot}, args...) = QQPlot(args)
@recipe f(h::QQPlot) = qqbuild(loc(qqsample(h.args[1]), qqsample(h.args[2]))...)

"""
    qqnorm(y; kw...)
    qqnorm!(y; kw...)

Plot the quantiles of `y` against the quantiles of a normal distribution fitted to `y`. Equivalent to `qqplot(Normal, y)`.

# Example
```julia
using Plots, StatsPlots
qqnorm(randn(100))
```
"""
@userplot QQNorm
recipetype(::Val{:qqnorm}, args...) = QQNorm(args)
@recipe f(h::QQNorm) = QQPlot((Normal, h.args[1]))
