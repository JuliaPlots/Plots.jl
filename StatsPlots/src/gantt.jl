"""
    gantt(names, start, stop; kw...)
    gantt!(names, start, stop; kw...)

Draw a Gantt chart: one horizontal bar from `start` to `stop` for each entry of `names`, the first task at the top. `start` and `stop` are dates, datetimes or numbers. `stop` can also be a vector of `Dates.Period`s, the duration of each task; numbers are always an end.

A name given more than once has several bars in its row, and `group` colors the bars by group.

The bars are a permuted `bar` plot, so axis keywords are swapped: `x` keywords such as `xlabel` or `xflip = false` act on the vertical axis of the names, `y` keywords such as `ylims` on the horizontal axis of the dates.

# Keyword arguments
- `bar_width = 0.5`: thickness of the bars, where neighbouring rows are 1 apart.

# Example
```julia
using Plots, StatsPlots, Dates
gantt(["design", "build", "test"], Date.(2021, [1, 4, 9]), Date.(2021, [5, 10, 12]))
gantt(["design", "build", "test"], Date.(2021, [1, 4, 9]), Month.([4, 6, 3]))
```
"""
@userplot Gantt
recipetype(::Val{:gantt}, args...) = Gantt(args)

@recipe function f(g::Gantt)
    names, start, stop = g.args
    length(names) == length(start) == length(stop) || throw(
        ArgumentError(
            "gantt needs `names`, `start` and `stop` of the same length, got $(length(names)), $(length(start)) and $(length(stop))",
        ),
    )
    eltype(stop) <: Period && (stop = start .+ stop)
    # dates and datetimes are counted in different units on the axis
    promote_type(eltype(start), eltype(stop)) ≡ DateTime && ((start, stop) = (DateTime.(start), DateTime.(stop)))
    # blank the rows of the other groups instead of dropping them, so that the rows keep the order of `names`
    group = pop!(plotattributes, :idxfilter, nothing)
    group ≡ nothing || (stop = [i in group ? s : missing for (i, s) in enumerate(stop)])

    seriestype := :bar
    permute := (:x, :y)
    fillrange := start
    bar_width --> 0.5
    xflip --> true  # the names are on `x` until they are permuted
    legend --> (group ≡ nothing ? false : :best)

    string.(names), stop
end
