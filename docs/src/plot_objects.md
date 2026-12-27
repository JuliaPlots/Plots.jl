# [Plot objects](@id object)

The [`plot`](@ref) function returns a bespoke julia type called [`Plot`](@ref).
The plot object.
It holds all the attributes of the plot itself its [`Subplot`](@ref)s and [`Series`](@ref).

```@docs
PlotsBase.Plot
PlotsBase.Subplot
PlotsBase.Series
```

## Plotting a series of another plot

`plot!` takes a `Series` and draws it again with its data and attributes, updating the limits of
the receiving plot. The series of a plot are in `pl.series_list`, those of one subplot in `pl[i].series_list`.

```@example series
using Plots
pl = plot([1 3; 2 1; 4 2], label = ["first" "second"], linestyle = :dash)
other = plot(0:4, 0:4, label = "other")
plot!(other, pl[1][2])
```

To copy several, plot them one at a time:

```@example series
copy_of_pl = plot()
foreach(s -> plot!(copy_of_pl, s), pl.series_list)
copy_of_pl
```
