using PlotsBase, Test
Sys.isunix() && with(:plotly) do
    @testset "Basic" begin
        @test backend() == PlotsBase.PlotlyBackend()

        pl = plot(rand(10))
        @test pl isa PlotsBase.Plot
        @test_nowarn PlotsBase.plotly_series(plot())
        @test !haskey(PlotsBase.plotly_series(pl)[1], :zmax)
    end

    @testset "an aspect ratio narrows linked axes too (#1407)" begin
        layout(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl))
        side(axis, size) = size * (last(axis[:domain]) - first(axis[:domain]))
        # square limits, so without a colorbar `spy` is as wide as it is high, at the default size of 600x400
        l = layout(plot(spy(rand(10, 10); colorbar = false), plot(2:6); link = :x, layout = (2, 1)))
        @test side(l[:xaxis1], 600) ≈ side(l[:yaxis1], 400)
        @test l[:yaxis1][:scaleanchor] == "x"
        l = layout(plot(plot(2:6), spy(rand(10, 10); colorbar = false); link = :y, layout = (1, 2)))
        @test side(l[:xaxis2], 600) ≈ side(l[:yaxis1], 400)
        # the y axis is written by the line, it keeps the ratio of `spy`
        @test l[:yaxis1][:scaleanchor] == "x2"
    end

    @testset "Shape outlines (#4603)" begin
        for width in (0, 2)
            pl = histogram(
                1:4; bins = 0:2:4, linecolor = :red, linewidth = width,
                linestyle = :dash, markerstrokewidth = 0,
            )
            trace = first(PlotsBase.plotly_series(pl))
            @test trace[:line][:color] == PlotsBase.rgba_string(PlotsBase.plot_color(:red))
            @test trace[:line][:width] == width
            @test trace[:line][:dash] == "dash"
        end
        for seriestype in (:scatter, :path)
            pl = plot(1:3; seriestype, markershape = :circle, markerstrokewidth = 0)
            @test all(t -> t[:marker][:line][:width] == 0, PlotsBase.plotly_series(pl))
        end
    end

    @testset "Axis line and tick widths (#1099, #4261)" begin
        layout = PlotsBase.plotly_layout(plot(1:2; xborder_width = 2, tick_line_width = 3))
        @test layout[:xaxis][:linewidth] == 2 && layout[:yaxis][:tickwidth] == 3
        @test !haskey(layout[:yaxis], :linewidth)
    end

    @testset "Annotation rotation (#3769)" begin
        pl = plot(rand(10))
        annotate!(pl, 5, 0.5, text("test", 10, rotation = 90))
        ann = only(filter(a -> a[:text] == "test", PlotsBase.plotly_layout(pl)[:annotations]))
        @test ann[:textangle] == -90
    end

    @testset "Bold text (#4131)" begin
        pl = plot(1:2; title = "t", fontweight = :bold, tickfontweight = :normal)
        layout = PlotsBase.plotly_layout(pl)
        @test only(layout[:annotations])[:font][:weight] == "bold"
        @test !haskey(layout[:xaxis][:tickfont], :weight) && layout[:xaxis][:titlefont][:weight] == "bold"
    end

    @testset "Plot x and y labels" begin
        pl = plot(plot(1:3), plot(1:3); plot_xlabel = "shared time", plot_ylabel = "shared value")
        anns = Dict(a[:text] => a for a in PlotsBase.plotly_layout(pl)[:annotations])
        @test haskey(anns, "shared time") && haskey(anns, "shared value")
        @test get(anns["shared time"], :textangle, 0) == 0 && anns["shared value"][:textangle] == -90
    end

    @testset "Outer legends have room of their own" begin
        layout(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl))
        lines(pos; kw...) = plot([1:5, 5:-1:1]; label = ["alpha" "beta"], legend = pos, kw...)

        l = layout(lines(:outertop; title = "title"))
        legend, title = l[:legend], only(l[:annotations])
        @test legend[:yanchor] == "top"
        # two entries are about 49 pixels high
        @test legend[:y] < title[:y] - 14 / 400
        @test l[:yaxis][:domain][2] < legend[:y] - 49 / 400

        l = layout(lines(:outerbottom; xlabel = "x"))
        @test l[:legend][:yanchor] == "bottom"
        @test l[:yaxis][:domain][1] > l[:legend][:y] + (49 + 30) / 400

        # beside the plot area, and short of the next subplot
        l = layout(plot(lines(:outerright), plot(1:5; ylabel = "y"); layout = 2))
        @test l[:yaxis2][:title][:standoff] == 2
        @test l[:legend][:xanchor] == "right"
        @test l[:legend][:x] < l[:xaxis2][:domain][1]
        @test l[:xaxis1][:domain][2] < l[:legend][:x] - 73 / 600

        l = layout(plot(plot(1:5), lines(:outerleft; ylabel = "y"); layout = 2))
        @test l[:legend2][:xanchor] == "left"
        @test l[:legend2][:x] > l[:xaxis1][:domain][2]
        @test l[:xaxis2][:domain][1] > l[:legend2][:x] + 73 / 600
        @test l[:yaxis2][:title][:standoff] == 2

        # beyond the right axis of a twin, which shares the legend
        pl = plot(1:5; label = "a", legend = :outerright)
        plot!(twinx(pl), 10:10:50; label = "b", ylabel = "right")
        l = layout(pl)
        @test l[:xaxis1][:domain][2] < l[:legend][:x] - (60 + 30) / 600

        # no room without labelled series
        @test layout(plot(1:5; label = "", legend = :outerright))[:xaxis][:domain] ==
            layout(plot(1:5; legend = false))[:xaxis][:domain]
        # a long list leaves half of the figure to the plot area
        l = layout(plot(rand(3, 30); label = permutedims(string.(1:30)), legend = :outertop))
        bottom, top = l[:yaxis][:domain]
        @test top - bottom > 0.4
    end

    @testset "Legend in one row" begin
        layout(; kw...) = (pl = plot(rand(3, 4); label = ["a" "b" "c" "d"], kw...); PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl))
        @test layout()[:legend][:orientation] == "v"
        @test layout(legend_column = -1)[:legend][:orientation] == "h"
        @test layout(legend_column = 4)[:legend][:orientation] == "h"
        @test layout(legend_column = 2)[:legend][:orientation] == "v"
        # the row takes less room below the plot than the column
        bottom(c) = layout(legend = :outerbottom, legend_column = c)[:yaxis][:domain][1]
        @test bottom(-1) < bottom(1) - 50 / 400
    end

    @testset "Guides, colorbars and outer legends keep clear of each other" begin
        layout(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl))
        # a y guide stays by its tick labels, away from the plot y label
        pl = plot(1:5; ylabel = "left", plot_ylabel = "shared")
        @test layout(pl)[:yaxis1][:title][:standoff] == 2
        @test layout(plot(1:5; ylabel = "left"))[:yaxis][:title] == "left"

        function colorbar(pl)
            t = first(t for t in PlotsBase.plotly_series(pl) if haskey(get(t, :marker, Dict()), :colorbar))
            return t[:marker][:colorbar]
        end
        # the colorbar goes beyond the right axis of a twin
        pl = scatter(1:5; marker_z = 1:5)
        plot!(twinx(pl), 10:10:50; ylabel = "right")
        l = layout(pl)
        @test colorbar(pl)[:x] > l[:xaxis1][:domain][2] + 30 / 600
        @test l[:yaxis2][:title][:standoff] == 2
        # also with the axis of the subplot itself
        pl = scatter(1:5; marker_z = 1:5, ymirror = true)
        l = layout(pl)
        @test colorbar(pl)[:x] > l[:xaxis][:domain][2] + 5 / 600
        # and the plot area leaves room for the colorbar of a twin
        pl = plot(1:5)
        scatter!(twinx(pl), 10:10:50; marker_z = 1:5)
        l = layout(pl)
        @test l[:xaxis1][:domain] == l[:xaxis2][:domain]
        @test l[:xaxis1][:domain][2] < 0.8

        # an outer legend on the right goes beyond the colorbar
        for pos in (:outerright, :outertopright, :outerbottomright)
            pl = heatmap(rand(3, 3); colorbar_title = "cb", legend = pos)
            plot!(pl, 1:2; label = "line")
            x = layout(pl)[:legend][:x]
            @test x > PlotsBase.plotly_series(pl)[1][:colorbar][:x] + 80 / 600
        end
        # and beyond a right axis, here with wide tick labels
        pl = plot(10_000:10_000:50_000; label = "a", legend = :outerright, ymirror = true, ylabel = "right")
        l = layout(pl)
        @test l[:legend][:x] > l[:xaxis][:domain][2] + 55 / 600
        @test l[:yaxis][:title][:standoff] == 2
        pl = plot(1:5; label = "a", legend = :outerright)
        plot!(twinx(pl), 10:10:50; label = "b", ylabel = "right")
        @test layout(pl)[:yaxis2][:title][:standoff] == 2
        # and short of the subplot to its right
        pl = plot(1:5)
        plot!(twinx(pl), 10:10:50; ylabel = "right")
        @test layout(pl)[:yaxis2][:title] == "right"
        @test layout(plot(pl, plot(1:5)))[:yaxis2][:title][:standoff] == 2
    end

    @testset "Annotations on a log axis (#2604)" begin
        pl = plot([1, 10, 100], [1, 10, 1000]; xscale = :log10, yscale = :log10, series_annotations = ["a", "b", "c"])
        annotate!(pl, 10, 100, "d")
        anns = Dict(a[:text] => (a[:x], a[:y]) for a in PlotsBase.plotly_layout(pl)[:annotations])
        @test anns["b"] == (1, 1) && anns["c"] == (2, 3) && anns["d"] == (1, 2)
    end

    @testset "Arrow heads (#4593)" begin
        arrows(pl) = filter(
            a -> a[:showarrow], (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl)[:annotations])
        )
        @test isempty(arrows(plot(1:3)))
        anns = arrows(quiver([1, 2, 3], [3, 2, 1]; quiver = ([1, 1, 1], [1, 2, 3])))
        @test length(anns) == 3
        @test (anns[1][:ax], anns[1][:ay], anns[1][:x], anns[1][:y]) == (1, 3, 2, 4)
        head, tail = arrows(plot(1:3; arrow = :both))
        @test (head[:ax], head[:ay], head[:x], head[:y]) == (2, 2, 3, 3)
        @test (tail[:ax], tail[:ay], tail[:x], tail[:y]) == (2, 2, 1, 1)
        @test only(arrows(plot(plot(1:2; arrow = true), plot(1:2))))[:axref] == "x"
        # each head takes the color of the segment it ends
        red, blue = "rgba(255, 0, 0, 1.000)", "rgba(0, 0, 255, 1.000)"
        anns = arrows(quiver([1, 2], [1, 1]; quiver = ([1, 1], [1, 1]), line_z = [1, 2], c = cgrad([:red, :blue])))
        @test [a[:arrowcolor] for a in anns] == [red, blue]
        head, tail = arrows(plot(1:3; arrow = :both, line_z = [1, 3, 3], c = cgrad([:red, :blue])))
        @test head[:arrowcolor] == blue && tail[:arrowcolor] == red
    end

    @testset "Contours" begin
        x = (-2π):0.1:(2π)
        y = (-π):0.1:π
        z = cos.(y) .* sin.(x')

        @testset "Contour line style" begin
            line = only(PlotsBase.plotly_series(contour(z; linewidth = 3, linestyle = :dash)))[:line]
            @test line[:width] == 3 && line[:dash] == "dash"
        end

        @testset "Contour numbers" begin
            @testset "Default" begin
                @test PlotsBase.plotly_series(contour(x, y, z))[1][:ncontours] ==
                    PlotsBase._series_defaults[:levels] + 2
            end
            @testset "Specified number" begin
                cont = contour(x, y, z, levels = 10)
                @test PlotsBase.plotly_series(cont)[1][:ncontours] == 12
            end
        end

        @testset "Contour values" begin
            @testset "Range" begin
                levels = -1:0.5:1
                pl = contour(x, y, z, levels = levels)
                @test pl[1][1].plotattributes[:levels] == levels
                @test PlotsBase.plotly_series(pl)[1][:contours][:start] == first(levels)
                @test PlotsBase.plotly_series(pl)[1][:contours][:end] == last(levels)
                @test PlotsBase.plotly_series(pl)[1][:contours][:size] == step(levels)
            end

            @testset "Set of contours" begin
                levels = [-1, -0.25, 0, 0.25, 1]
                levels_range =
                    range(first(levels), stop = last(levels), length = length(levels))
                pl = contour(x, y, z, levels = levels)
                @test pl[1][1].plotattributes[:levels] == levels
                series_dict = @test_logs (
                    :warn,
                    """
                    setting arbitrary contour levels with Plotly backend is not supported;
                    use a range to set equally-spaced contours or an integer to set the
                    approximate number of contours with the keyword `levels`.
                    Setting levels to -1.0:0.5:1.0
                    """,
                ) PlotsBase.plotly_series(pl)
                @test series_dict[1][:contours][:start] == first(levels_range)
                @test series_dict[1][:contours][:end] == last(levels_range)
                @test series_dict[1][:contours][:size] == step(levels_range)
            end
        end
    end

    @testset "Colorbar" begin
        cbar(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_series(pl)[1][:colorbar])

        pl = heatmap(rand(10, 10); colorbar_title = "cbar")
        cb = cbar(pl)
        @test cb[:title][:text] == "cbar"
        # backend defaults are kept when nothing is requested
        @test !haskey(cb, :outlinewidth)
        @test !haskey(cb, :thickness)

        len, thickness =
            cb[:len], PlotsBase.Plotly.plotly_domain(pl[1])[1] |> diff |> first
        cb = cbar(
            heatmap(
                rand(10, 10);
                colorbar_width = 0.1,
                colorbar_height = 0.5,
                colorbar_border_color = :red,
                colorbar_border_width = 2,
                colorbar_tick_font_color = :blue,
            ),
        )
        @test cb[:len] ≈ 0.5len
        @test cb[:thicknessmode] == "fraction"
        @test cb[:thickness] ≈ 0.1thickness
        @test cb[:outlinewidth] == 2
        @test cb[:outlinecolor] == PlotsBase.rgba_string(PlotsBase.plot_color(:red))
        @test cb[:tickfont][:color] == PlotsBase.rgba_string(PlotsBase.plot_color(:blue))

        # `colorbar` picks the side, which takes the room from the plot area there
        for (side, h, xanchor, yanchor) in (
                (:right, false, "left", "middle"), (:left, false, "right", "middle"),
                (:top, true, "center", "bottom"), (:bottom, true, "center", "top"),
            )
            pl = heatmap(rand(10, 10); colorbar = side, colorbar_width = 0.5, colorbar_title = "z")
            cb = cbar(pl)
            xd, yd = PlotsBase.Plotly.plotly_domain(pl[1])
            @test get(cb, :orientation, "v") == (h ? "h" : "v")
            @test get(cb, :xanchor, h ? "center" : "left") == xanchor
            @test get(cb, :yanchor, "middle") == yanchor
            side ≡ :right && @test cb[:x] ≥ xd[2]
            side ≡ :left && @test cb[:x] < xd[1]
            side ≡ :top && @test cb[:y] ≥ yd[2]
            side ≡ :bottom && @test cb[:y] < yd[1]
            # the width of a horizontal colorbar is its length
            h ? (@test cb[:len] ≈ 0.5(xd[2] - xd[1])) : (@test cb[:thickness] ≈ 0.5(xd[2] - xd[1]))
        end

        # the colorbars of twins on the same side take the room once
        pl = scatter(1:3; marker_z = 1:3)
        PlotsBase.prepare_output(pl)
        own = PlotsBase.Plotly.plotly_domain(pl[1])[1][2]
        scatter!(twinx(pl), 3:-1:1; marker_z = 1:3)
        PlotsBase.prepare_output(pl)
        @test count(PlotsBase.hascolorbar, pl.subplots) == 2
        @test PlotsBase.Plotly.plotly_domain(pl[1])[1][2] > own - 0.15

        # setting the border color alone is enough to request a border
        @test cbar(heatmap(rand(10, 10); colorbar_border_color = :red))[:outlinewidth] == 1

        # a scatter trace takes its colorbar from the marker (#4942)
        pl = scatter(rand(5); marker_z = rand(5), colorbar_title = "z")
        PlotsBase.prepare_output(pl)
        marker = last(PlotsBase.plotly_series(pl))[:marker]
        @test marker[:showscale]
        @test marker[:colorbar][:title][:text] == "z"
        @test marker[:colorbar][:x] == last(PlotsBase.Plotly.plotly_domain(pl[1])[1])
        # and so does a bar, drawn as shapes
        pl = bar(1:3; marker_z = 1:3, colorbar_title = "z")
        PlotsBase.prepare_output(pl)
        @test last(PlotsBase.plotly_series(pl))[:marker][:colorbar][:title][:text] == "z"

        cb = cbar(heatmap(rand(10, 10); colorbar_ticks = ([0.2, 0.8], ["lo", "hi"])))
        @test cb[:tickmode] == "array"
        @test cb[:tickvals] == [0.2, 0.8]
        @test cb[:ticktext] == ["lo", "hi"]

        @test cbar(heatmap(rand(10, 10); colorbar_ticks = :none))[:showticklabels] == false

        # tick marks
        cb = cbar(heatmap(rand(10, 10)))
        @test !haskey(cb, :tickwidth)
        cb = cbar(
            heatmap(rand(10, 10); colorbar_tick_color = :blue, colorbar_tick_line_width = 2),
        )
        @test cb[:tickwidth] == 2
        @test cb[:tickcolor] == PlotsBase.rgba_string(PlotsBase.plot_color(:blue))

        # a custom formatter must reach the labels
        cb = cbar(heatmap(rand(10, 10); colorbar_formatter = x -> "test"))
        @test cb[:tickmode] == "array"
        @test all(==("test"), cb[:ticktext])

        # a log colorbar scale maps the colors, not only the labels
        z = reshape(collect(0.01:0.01:1), 10, 10)
        series(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_series(pl)[1])
        linear, logged = series(heatmap(z)), series(heatmap(z; colorbar_scale = :log10))
        @test linear[:zmin] ≈ 0.01 && linear[:zmax] ≈ 1
        @test logged[:zmin] ≈ -2 && logged[:zmax] ≈ 0
        @test logged[:z] ≈ log10.(linear[:z])
        @test logged[:colorbar][:tickvals] ≈ [-2, -1, 0]
    end

    @testset "Ribbon with a gap (#2923)" begin
        t = first(PlotsBase.plotly_series(plot(1:5, 1:5; ribbon = [1, 1, NaN, 1, 1])))
        # a polygon for each side of the gap, which `toself` closes on its own
        @test t[:fill] == "toself" && count(isnan, t[:y]) == 1 && length(t[:x]) == 9
        # a gap in the data splits the line, each part takes its part of the ribbon
        fills = filter(t -> get(t, :fill, nothing) == "toself", PlotsBase.plotly_series(plot(1:5, [1, 2, NaN, 2, 1]; ribbon = 0.5)))
        @test [t[:x] for t in fills] == [[1, 2, 2, 1], [4, 5, 5, 4]]
    end

    @testset "Ribbon without a line shows its fill in the legend (#3162)" begin
        legend(; kw...) = [t[:showlegend] for t in PlotsBase.plotly_series(plot(1:3; ribbon = 0.5, label = "a", kw...))]
        @test legend(linealpha = 0) == legend(linewidth = 0) == [true, false]
        @test legend() == [false, true]
    end

    @testset "Scatter with markers per point (#3778)" begin
        colors = [:red, :blue, :green]
        traces = PlotsBase.plotly_series(scatter(1:3, 1:3; markercolor = colors, hover = ["a", "b", "c"]))
        @test length(traces) == 1
        @test only(traces)[:marker][:color] == PlotsBase.rgba_string.(PlotsBase.plot_color.(colors))
        @test only(traces)[:text] == ["a", "b", "c"]
        @test length(PlotsBase.plotly_series(scatter(1:3, 1:3, 1:3; markersize = 1:3))) == 1
        # plotly draws markers of varying size at 0.7 opacity unless told otherwise
        @test only(PlotsBase.plotly_series(scatter(1:3, 1:3; markersize = 1:3)))[:marker][:opacity] == 1
    end

    @testset "Each subplot has a legend of its own, which its twins share (#673)" begin
        pl = plot(plot(1:2; label = "a"), plot(1:2; label = "b"))
        PlotsBase.prepare_output(pl)
        l, s = PlotsBase.plotly_layout(pl), PlotsBase.plotly_series(pl)
        @test !haskey(s[1], :legend) && s[2][:legend] == "legend2"
        @test l[:legend][:x] ≤ PlotsBase.Plotly.plotly_domain(pl[1])[1][2] < l[:legend2][:x]
        pl = plot(1:2; label = "a")
        plot!(twinx(pl), 2:3; label = "b")
        PlotsBase.prepare_output(pl)
        @test !haskey(PlotsBase.plotly_layout(pl), :legend2) && !any(t -> haskey(t, :legend), PlotsBase.plotly_series(pl))
    end

    @testset "Legend of a subplot that is not the last" begin
        l = PlotsBase.plotly_layout(plot(plot(1:2; label = "a", legend = :bottomleft), plot(1:2; legend = false)))
        @test l[:showlegend] && l[:legend][:xanchor] == "left"
        @test !PlotsBase.plotly_layout(plot(plot(1:2; legend = false), plot(1:2; legend = false)))[:showlegend]
    end

    @testset "Outer legends sit outside the plot" begin
        for pos in (:outertop, :outerbottom, :outerleft, :outerright, :outertopleft, :outertopright, :outerbottomleft, :outerbottomright)
            pl = plot(1:2; label = "a", legend = pos)
            PlotsBase.prepare_output(pl)
            leg = PlotsBase.plotly_layout(pl)[:legend]
            (x0, x1), (y0, y1) = PlotsBase.Plotly.plotly_domain(pl[1])
            @test leg[:x] < x0 || leg[:x] > x1 || leg[:y] < y0 || leg[:y] > y1
        end
        # a legend placed by its angle
        @test PlotsBase.plotly_layout(plot(1:2; label = "a", legend = (0, :outer)))[:legend][:xanchor] == "right"
        @test PlotsBase.plotly_layout(plot(1:2; label = "a", legend = 180))[:legend][:xanchor] == "left"
    end

    @testset "Steps show their marker in the legend (#4928)" begin
        traces = PlotsBase.plotly_series(plot(1:3; seriestype = :steppost, marker = :circle, label = "a"))
        key = only(filter(t -> t[:showlegend], traces))
        @test key[:mode] == "lines+markers" && key[:marker][:symbol] == "circle" && key[:x] == [nothing]
        @test length(PlotsBase.plotly_series(plot(1:3; seriestype = :steppost))) == 1
        key = only(filter(t -> t[:showlegend], PlotsBase.plotly_series(plot(1:3; seriestype = :steppost, marker = :vline, c = :red, label = "a"))))
        @test key[:marker][:line][:color] == "rgba(255, 0, 0, 1.000)"
    end

    @testset "Legend order" begin
        function ranks(order)
            pl = plot(rand(2, 3), label = :auto, legend_order = order)
            return [get(s, :legendrank, nothing) for s in PlotsBase.plotly_series(pl)]
        end
        @test ranks(:normal) == fill(nothing, 3)
        @test ranks(:reversed) == [3, 2, 1]
        @test ranks([2, 3, 1]) == [3, 1, 2]
    end

    @testset "Guide that is not a string (#3569)" begin
        @test PlotsBase.plotly_layout(plot(1:3; ylabel = true))[:yaxis][:title] == "true"
    end

    @testset "An x guide stays by its tick labels (#4046)" begin
        layout = PlotsBase.plotly_layout(plot(1:3; xlabel = "x", ylabel = "y"))
        @test (layout[:xaxis][:title][:text], layout[:xaxis][:title][:standoff]) == ("x", 2)
        @test layout[:yaxis][:title] == "y"
        @test PlotsBase.plotly_layout(plot(1:3))[:xaxis][:title] == ""
    end

    @testset "Margins" begin
        # the subplots are laid out with their margins, and plotly adds nothing of its own
        pl = plot(1:3; axis = false, ticks = false)
        PlotsBase.prepare_output(pl)
        lay = PlotsBase.plotly_layout(pl)
        @test all(==(0), values(lay[:margin]))
        @test lay[:xaxis][:ticks] == "" && !lay[:xaxis][:automargin]
    end

    @testset "Ribbon without markers (#3537)" begin
        pl = plot(1:4; ribbon = 0.5, markershape = :circle)
        traces = PlotsBase.plotly_series(pl)
        @test length(traces) == 2
        @test !haskey(traces[1], :marker)
        @test traces[1][:mode] == "lines"
        @test traces[2][:mode] == "lines+markers"
        @test haskey(traces[2], :marker)
    end

    @testset "Fill to a number or to the edge of the plot area (#4075)" begin
        bound(fr) = first(PlotsBase.plotly_series(plot([1, 2], [0.5, 0.5]; fillrange = fr, ylims = (0, 2), markershape = :circle)))
        @test bound(Inf)[:y] == [2, 2] && bound(-Inf)[:y] == [0, 0]
        @test bound(1)[:y] == [1, 1] && !haskey(bound(1), :marker)
        @test bound((0.5, Inf))[:y] == [0.5, 0.5, 2, 2]
        @test length(PlotsBase.plotly_series(scatter(1:3; ribbon = 0.5))) == 2
        @test last(PlotsBase.plotly_series(plot(1:3; ribbon = 0.5, test = "me")))[:test] == "me"
    end

    @testset "Extra kwargs" begin
        pl = plot(1:5, test = "me")
        @test PlotsBase.plotly_series(pl)[1][:test] == "me"
        pl = plot(1:5, test = "me", extra_kwargs = :plot)
        @test PlotsBase.plotly_layout(pl)[:test] == "me"
    end

    @testset "Mirrored axes (#2956)" begin
        pl = plot(1:3; title = "a")
        plot!(twinx(pl), 3:-1:1)
        l = PlotsBase.plotly_layout(plot(pl, plot(1:3)))
        @test l[:yaxis2][:side] == "right"
        # with no background of its own over the series of the first axis
        @test l[:xaxis2][:overlaying] == "x1" && l[:yaxis2][:overlaying] == "y1"
        l = PlotsBase.plotly_layout(plot(1:3; xmirror = true, ymirror = true))
        @test l[:xaxis][:side] == "top" && l[:yaxis][:side] == "right"
    end

    @testset "Aspect ratio" begin
        # plotly keeps it at the size it draws the plot, github.com/JuliaPlots/Plots.jl/issues/4891
        yaxis(pl, k = :yaxis) = PlotsBase.plotly_layout(pl)[k]
        ax = yaxis(plot(1:3, aspect_ratio = 2))
        @test ax[:scaleanchor] == "x" && ax[:scaleratio] == 2 && ax[:constrain] == "domain"
        @test yaxis(plot(1:3, aspect_ratio = :equal))[:scaleratio] == 1
        @test !haskey(yaxis(plot(1:3)), :scaleanchor)
        @test !haskey(yaxis(plot(1:3, aspect_ratio = :equal, yscale = :log10)), :scaleanchor)
        pl = plot(plot(1:3), plot(1:3, aspect_ratio = :equal), layout = 2)
        @test !haskey(yaxis(pl, :yaxis1), :scaleanchor) && yaxis(pl, :yaxis2)[:scaleanchor] == "x2"
    end

    @testset "Minor ticks (#4653)" begin
        xaxis(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl)[:xaxis])
        @test !haskey(xaxis(plot(1:10)), :minor)
        minor = xaxis(plot(1:10; minorticks = true))[:minor]
        @test !isempty(minor[:tickvals])
        @test minor[:ticks] == "inside"
        @test !minor[:showgrid]
        @test xaxis(plot(1:10; minorgrid = true))[:minor][:showgrid]
    end

    @testset "Wireframe line width" begin
        s = only(PlotsBase.plotly_series(wireframe(1:3, 1:3, [1 2 3; 2 3 4; 3 4 5]; linewidth = 3)))
        @test s[:contours][:x][:width] == 3
    end

    @testset "Log tick labels as superscripts (#3959)" begin
        pl = plot([1, 1.0e-4]; yscale = :log10, yticks = [1.0e-4, 1])
        PlotsBase.prepare_output(pl)
        @test PlotsBase.plotly_layout(pl)[:yaxis][:ticktext] == ["10<sup>−4</sup>", "10<sup>0</sup>"]
        # the markup takes no room beside the axis
        function left_edge(ticks)
            pl = plot(1:2; yticks = ([1, 2], ticks))
            PlotsBase.prepare_output(pl)
            return PlotsBase.plotly_layout(pl)[:xaxis][:domain][1]
        end
        @test left_edge(["10<sup>1</sup>", "10<sup>2</sup>"]) == left_edge(["101", "102"])
    end

    @testset "3D subplots keep their axes" begin
        t = 1:3
        pl = plot(path3d(t, t, t; zscale = :log10, zlabel = "z1"), path3d(t, t, t; xlabel = "x2"))
        l = PlotsBase.plotly_layout(pl)
        @test l[:scene][:zaxis][:type] == "log" && l[:scene][:zaxis][:title] == "z1"
        @test l[:scene2][:xaxis][:title] == "x2"
        @test [s[:scene] for s in PlotsBase.plotly_series(pl)] == ["scene", "scene2"]
    end

    @testset "3D scene aspect" begin
        scene(pl) = PlotsBase.plotly_layout(pl)[:scene]

        @testset "#5044 - default is data independent" begin
            # `plotly.js` defaults `scene.aspectmode` to `"auto"`, which proportions the box
            # to the data ranges but flips to `"cube"` once one axis spans more than 4x the
            # two others - so the same code produced different boxes for different data
            for zmax in (1, 2, 5, 100)  # crosses the `"auto"` 4x threshold
                pl = plot(1:3, 1:3, range(0, zmax, length = 3))
                @test scene(pl)[:aspectmode] == "cube"  # as `GR` and `PythonPlot` do
            end
        end

        @testset "`aspect_ratio = :equal`" begin
            # the box must follow the *axis limits*, so that one data unit is the same
            # length on each axis. `"data"` cannot express this: `plotly` computes it from
            # the traces and ignores these limits
            for ar in (:equal, 1, 1 // 1, true)
                sc = scene(
                    plot(
                        1:3, 1:3, 1:3;
                        aspect_ratio = ar, xlims = (0, 10), ylims = (0, 5), zlims = (0, 1),
                    ),
                )
                @test sc[:aspectmode] == "manual"
                @test sc[:aspectratio][:x] ≈ 1
                @test sc[:aspectratio][:y] ≈ 0.5
                @test sc[:aspectratio][:z] ≈ 0.1
            end
            # equal limits collapse to a cube, matching `GR`
            sc = scene(
                plot(
                    1:3, 1:3, 1:3;
                    aspect_ratio = :equal, xlims = (0, 4), ylims = (1, 5), zlims = (-2, 2),
                ),
            )
            @test sc[:aspectratio][:x] ≈ sc[:aspectratio][:y] ≈ sc[:aspectratio][:z] ≈ 1

            @testset "log scales are measured in decades" begin
                # `plotly_axis` reports a `:log10` range already scaled, so the box has to
                # be sized the same way - a raw data span would stretch it by orders of
                # magnitude (x here spans 3 decades, not 999 units)
                sc = scene(
                    plot(
                        [1, 1000], [0, 1], [0, 1];
                        seriestype = :surface, xscale = :log10, aspect_ratio = :equal,
                    ),
                )
                @test collect(sc[:xaxis][:range]) ≈ [0, 3]
                @test sc[:aspectratio][:x] / sc[:aspectratio][:y] ≈ 3
            end
        end

        @testset "explicit `aspect_ratio`" begin
            @test scene(plot(1:3, 1:3, 1:3, aspect_ratio = :none))[:aspectmode] == "cube"

            sc = scene(plot(1:3, 1:3, 1:3, aspect_ratio = [1, 2, 3]))
            @test sc[:aspectmode] == "manual"
            @test sc[:aspectratio][:x] == 1
            @test sc[:aspectratio][:y] == 2
            @test sc[:aspectratio][:z] == 3
        end

        # 2D subplots have no `scene`
        @test !haskey(PlotsBase.plotly_layout(plot(1:3, aspect_ratio = :equal)), :scene)
    end

    @testset "Native ticks" begin
        @test PlotsBase.plotly_series(plot(1:3; ticks = :native))[1][:x] == 1:3
        pl = plot(Dates.Date(2020):Dates.Day(1):Dates.Date(2020, 1, 3), 1:3; ticks = :native)
        @test all(startswith.(PlotsBase.plotly_series(pl)[1][:x], ["2020-01-0$i" for i in 1:3]))
        pl = plot(Dates.Time(1):Dates.Hour(1):Dates.Time(3), 1:3; ticks = :native)
        @test all(endswith.(PlotsBase.plotly_series(pl)[1][:x], ["0$i:00:00" for i in 1:3]))
    end

    @testset "Polar plot turned by `theta_offset` (#4223), clockwise with `xflip` (#3396)" begin
        pl = plot(1:5; proj = :polar, theta_offset = π / 2, xflip = true)
        PlotsBase.prepare_output(pl)
        angularaxis = PlotsBase.plotly_layout(pl)[:polar][:angularaxis]
        @test angularaxis[:rotation] ≈ 90
        @test angularaxis[:direction] == "clockwise"
    end

    @testset "Polar plots apply the axis settings" begin
        function polar_layout(pl, key = :polar)
            PlotsBase.prepare_output(pl)
            return PlotsBase.plotly_layout(pl)[key]
        end
        pl = plot(
            1:5; proj = :polar, ylims = (0, 8), yticks = [2, 6], xticks = ([0, π / 2], ["a", "b"]),
            grid = false, tickfontsize = 10,
        )
        polar = polar_layout(pl)
        @test !any(k -> haskey(PlotsBase.plotly_layout(pl), k), (:angularaxis, :radialaxis))
        angularaxis, radialaxis = polar[:angularaxis], polar[:radialaxis]
        @test angularaxis[:tickvals] == [0, 90]
        @test angularaxis[:ticktext] == ["a", "b"]
        @test !haskey(angularaxis, :range)
        @test radialaxis[:range] == (0, 8)
        @test radialaxis[:tickvals] == [2, 6]
        @test angularaxis[:tickfont][:size] == radialaxis[:tickfont][:size] == 14
        @test !angularaxis[:showgrid] && !radialaxis[:showgrid]

        polar = polar_layout(plot(1:5; proj = :polar))
        @test !haskey(polar[:angularaxis], :tickvals)
        @test polar[:angularaxis][:showgrid] && polar[:radialaxis][:showgrid]

        polar = polar_layout(plot(1:5; proj = :polar, ticks = (max = 0,)))
        @test isempty(polar[:angularaxis][:tickvals])

        polar = polar_layout(plot(1:5; proj = :polar, xticks = [0, π / 2], yflip = true, showaxis = false))
        @test polar[:angularaxis][:ticktext] == ["0°", "90°"]
        @test first(polar[:radialaxis][:range]) > last(polar[:radialaxis][:range])
        @test !polar[:radialaxis][:showline] && !polar[:radialaxis][:showticklabels]

        polar = polar_layout(plot(1:5; proj = :polar, xflip = true, ticks = :native))
        @test polar[:angularaxis][:direction] == "clockwise"
        polar = polar_layout(plot(1:5; proj = :polar, flip = true, ticks = :native))
        @test polar[:radialaxis][:autorange] == "reversed" && !haskey(polar[:angularaxis], :autorange)

        polar = polar_layout(plot(plot(), plot(1:5; proj = :polar, ylims = (0, 8))), :polar2)
        @test polar[:radialaxis][:range] == (0, 8)
    end

    @testset "Polar subplot domain (#2963)" begin
        pl = plot(plot(), plot(1:5, proj = :polar))
        PlotsBase.prepare_output(pl)
        trace = only(filter(t -> t[:type] == :scatterpolar, PlotsBase.plotly_series(pl)))
        @test trace[:subplot] == "polar2"
        x_domain = PlotsBase.plotly_layout(pl)[:polar2][:domain][:x]
        @test 0.4 < x_domain[1] < x_domain[2] ≤ 1
        pl = plot(plot(1:5, proj = :polar), plot())
        PlotsBase.prepare_output(pl)
        trace = only(filter(t -> t[:type] == :scatterpolar, PlotsBase.plotly_series(pl)))
        @test trace[:subplot] == "polar"
        @test PlotsBase.plotly_layout(pl)[:polar][:domain][:x][2] < 0.6
    end

    @testset "The colorbar trace of a polar subplot is on it" begin
        θ = 0:0.1:2π
        pl = plot(
            heatmap([1 2; 3 4]),
            scatter(θ, sin.(θ); proj = :polar, marker_z = θ),
            plot(θ, sin.(θ); proj = :polar, line_z = θ),
            plot(θ, sin.(θ); proj = :polar, fill_z = θ, fill = 0),
        )
        PlotsBase.prepare_output(pl)
        traces = PlotsBase.plotly_series(pl)[2:end]
        @test all(t -> t[:type] in (:scatterpolar, "scatterpolar"), traces)
        @test unique(t[:subplot] for t in traces) == ["polar2", "polar3", "polar4"]
    end

    @testset "Surface with mismatched arrays" begin
        xs = range(-1, 1, length = 5)
        zs = [x^2 + y^2 for x in xs, y in xs]
        @test_throws ArgumentError PlotsBase.plotly_series(surface(xs, zs, xs))
        @test PlotsBase.plotly_series(surface(xs, xs, zs))[1][:type] == "surface"
    end

    @testset "Images are drawn as an image trace (#5050)" begin
        trace = only(PlotsBase.plotly_series(plot([RGB(1, 0, 0) RGB(0, 0, 1)])))
        @test trace[:type] == "image"
        @test trace[:z] == [[(255, 0, 0, 1.0), (0, 0, 255, 1.0)]]
        @test (trace[:x0], trace[:dx], trace[:y0], trace[:dy]) == (1, 1, 1, 1)
        trace = only(PlotsBase.plotly_series(plot(0:10:30, 1:2, fill(Gray(0.2), 2, 3))))
        @test trace[:z][1][1] == (51, 51, 51, 1.0)
        @test (trace[:x0], trace[:dx], trace[:y0], trace[:dy]) == (5, 10, 1, 1)
    end

    @testset "Shape markers are drawn as circles" begin
        for pl in (scatter(1:3; markershape = PlotsBase.Shape(:star5)), scatter3d(1:3, 1:3, 1:3; markershape = PlotsBase.Shape(:star5)))
            @test all(t -> t[:marker][:symbol] == "circle", PlotsBase.plotly_series(pl))
        end
    end

    @testset "Line markers take the marker color" begin
        stroke(m) = first(PlotsBase.plotly_series(scatter(1:2; m, c = :red, msc = :black)))[:marker][:line][:color]
        @test stroke(:vline) == stroke(:hline) == "rgba(255, 0, 0, 1.000)"
        @test stroke(:circle) == "rgba(0, 0, 0, 1.000)"
    end

    @testset "markerstrokestyle is not supported (#4877)" begin
        delete!(get!(Set{Symbol}, PlotsBase._already_warned, :plotly), :markerstrokestyle)
        @test_logs (:warn, r"markerstrokestyle not supported") scatter(1:2; markerstrokestyle = :dash)
    end

    @testset "3d annotations are placed in the scene (#362)" begin
        pl = plot(1:3, 1:3, 1:3; annotations = (1, 2, 3, "Hej"))
        lay = PlotsBase.plotly_layout(pl)
        @test isempty(lay[:annotations])
        ann = only(lay[:scene][:annotations])
        @test (ann[:x], ann[:y], ann[:z], ann[:text]) == (1, 2, 3, "Hej")
    end

    @testset "series annotations of a 3d plot are placed in the scene" begin
        pl = scatter3d([0, 1, 0], [0, 0, 1], [0, 1, 2]; series_annotations = ["A", "B", "C"])
        lay = PlotsBase.plotly_layout(pl)
        @test isempty(lay[:annotations])
        @test [(a[:x], a[:y], a[:z], a[:text]) for a in lay[:scene][:annotations]] == [(0, 0, 0, "A"), (1, 0, 1, "B"), (0, 1, 2, "C")]
    end

    @testset "Title positions" begin
        function title(loc)
            pl = plot(1:3; title = "t", titlelocation = loc)
            PlotsBase.prepare_output(pl)
            return PlotsBase.plotly_layout(pl)[:annotations][1]
        end
        left, right = title(:left), title(:right)
        @test left[:x] < right[:x] && right[:xanchor] ≡ :right
        @test title((0.2, 0.9))[:x] ≈ left[:x] + 0.2(right[:x] - left[:x])
    end

    @testset "Aspect ratio with fixed limits shrinks the domain" begin
        for ar in (3, 0.2)  # narrower, then flatter than the plot area
            pl = plot(1:3; aspect_ratio = ar, lims = (1, 3), size = (600, 300))
            PlotsBase.prepare_output(pl)
            xd, yd = PlotsBase.Plotly.plotly_domain(pl[1])
            @test 600(xd[2] - xd[1]) / 300(yd[2] - yd[1]) ≈ 1 / ar
        end
    end

    @testset "Colorscales of a color vector or a categorical gradient" begin
        cs(c) = PlotsBase.plotly_series(heatmap(rand(3, 3); color = c))[1][:colorscale]
        @test first.(cs([:red, :blue, :green])) == [0, 0.5, 1]
        @test last.(cs([:red])) == fill("rgba(255, 0, 0, 1.000)", 2)
        @test first.(cs(cgrad(:viridis, 3; categorical = true))) ≈ [0, 1 / 3, 1 / 3, 2 / 3, 2 / 3, 1]
    end

    @testset "Error bars without caps (#2156)" begin
        @test all(s -> s[:mode] == "lines", PlotsBase.plotly_series(plot(1:3; xerror = 0.3, errorbar_capsize = 0)))
    end

    @testset "Color limits of equal values" begin
        for z in (fill(2, 2, 2), [2 nextfloat(2.0)])
            d = PlotsBase.plotly_series(heatmap(z))[1]
            @test d[:zmin] ≈ 1.5 && d[:zmax] ≈ 2.5
        end
    end

    @testset "Heatmap given the edges of its cells" begin
        s = only(PlotsBase.plotly_series(heatmap(0:3, 0:2, rand(2, 3))))
        @test s[:x] == 0:3 && s[:y] == 0:2
    end

    @testset "Heatmap colored between the centers of its cells (#2857)" begin
        @test only(PlotsBase.plotly_series(heatmap(rand(2, 3); interpolate = true)))[:zsmooth] == "best"
        @test !haskey(only(PlotsBase.plotly_series(heatmap(rand(2, 3)))), :zsmooth)
    end

    @testset "mesh3d connections that do not fit" begin
        mesh(c) = PlotsBase.plotly_series(mesh3d([0, 1, 0], [0, 0, 1], [0, 0, 0]; connections = c))
        @test_throws "equally sized arrays" mesh(([0], [1, 2], [2]))
        @test_throws "has to be either" mesh("x")
        # a color for each polygon, given to its triangles
        s = only(PlotsBase.plotly_series(mesh3d([0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5); connections = [(1, 2, 3, 4), (2, 5, 3)], fillcolor = [:red, :blue])))
        @test s[:facecolor] == ["rgba(255, 0, 0, 1.000)", "rgba(255, 0, 0, 1.000)", "rgba(0, 0, 255, 1.000)"]
    end

    @testset "mesh3d with a value for each vertex (#3480)" begin
        mesh(fill_z; kw...) = only(PlotsBase.plotly_series(mesh3d([0, 1, 1, 0, 2], [0, 0, 1, 1, 0], zeros(5); fill_z, kw...)))
        for connections in (nothing, [(1, 2, 3, 4), (2, 5, 3)], ([0, 0, 1], [1, 2, 4], [2, 3, 2]))
            s = mesh(1:5; connections)
            @test s[:intensity] == 1:5
            @test s[:intensitymode] == "vertex"
        end
        # as many values as faces color the faces
        s = mesh([1, 2]; connections = [(1, 2, 3, 4), (2, 5, 3)])
        @test (s[:intensity], s[:intensitymode]) == ([1, 1, 2], "cell")
        s = mesh(1:5; connections = ([0, 0, 0, 1, 1], [1, 2, 3, 2, 4], [2, 3, 1, 3, 2]))
        @test (s[:intensity], s[:intensitymode]) == (1:5, "cell")
    end

    @testset "z values color a surface, or get a colorbar series" begin
        @test haskey(only(PlotsBase.plotly_series(surface(rand(3, 3); fill_z = rand(3, 3)))), :surfacecolor)
        for kw in ((; fill_z = 1:3, fillrange = 0), (; line_z = 1:3))
            marker = last(PlotsBase.plotly_series(plot(1:3; kw...)))[:marker]
            @test marker[:showscale] && (marker[:cmin], marker[:cmax]) == (1, 3)
        end
    end

    @testset "lighting = false (#4790)" begin
        unlit = Dict(:ambient => 1, :diffuse => 0, :specular => 0, :fresnel => 0)
        mesh(; kw...) = only(PlotsBase.plotly_series(mesh3d([0, 1, 0], [0, 0, 1], [0, 0, 0]; kw...)))
        surf(; kw...) = only(PlotsBase.plotly_series(surface(rand(3, 3); kw...)))
        for trace in (surf, mesh)
            @test !haskey(trace(), :lighting)
            @test trace(lighting = false)[:lighting] == unlit
            @test trace(lighting = Dict(:ambient => 0.5))[:lighting] == Dict(:ambient => 0.5)
        end
    end

    @testset "Hover and json" begin
        @test only(PlotsBase.plotly_series(plot(1:3; hover = :none)))[:hoverinfo] == "none"
        @test PlotsBase.plotly_layout(plot(1:3; hover = false))[:hovermode] == "none"
        json = JSON.parse(sprint(show, MIME("application/vnd.plotly.v1+json"), plot(1:3)))
        @test json["data"][1]["y"] == [1, 2, 3]
        html = sprint(show, MIME("text/html"), plot(1:3))
        # the data and the layout are not indented, so the call is a single line
        @test occursin(r"Plotly\.newPlot\(.*\);\n", html)
        # a label cannot end the script
        pl = plot(1:3; title = "a</script>b", label = "<!--")
        html = sprint(show, MIME("text/html"), pl)
        @test !occursin("a</script>", html) && !occursin("<!--", html)
        call = match(r"newPlot\('[^']*', (.*)\);\n", html)[1]
        data, layout = JSON.parse("[$call]")
        @test only(data)["name"] == "<!--" && occursin("a</script>b", JSON.json(layout))
        # json has no `NaN`
        z = [1.0 NaN; Inf 4]
        for mime in ("application/vnd.plotly.v1+json", "text/html")
            @test occursin("null", sprint(show, MIME(mime), heatmap(z)))
            @test !occursin(r"NaN|Inf", sprint(show, MIME("application/vnd.plotly.v1+json"), heatmap(z)))
        end
    end

    @testset "Loading of the libraries" begin
        html(; kw...) = sprint(show, MIME("text/html"), plot(1:3; kw...))
        @test occursin("const url = '$(PlotsBase._plotly_cdn_url)'", html())
        @test !occursin("mathjax", html())
        @test occursin("await import('https://cdn.jsdelivr.net/npm/mathjax", html(extra_plot_kwargs = Dict(:include_mathjax => "cdn")))
        @test occursin("<script src=\"file:///a/MathJax.js\">", html(extra_plot_kwargs = Dict(:include_mathjax => "/a/MathJax.js")))
    end
end

@testset "Plotly native data, tick positions, legend coordinates and colorbar traces" begin
    with(:plotly) do
        x(pl) = first(PlotsBase.plotly_series(pl))[:x]
        @test x(plot(["a", "b"], [1, 2]; xticks = :native)) == ["a", "b"]
        @test x(plot(DateTime(2020):Hour(12):DateTime(2020, 1, 2), 1:3; xticks = :native)) ==
            ["2020-01-01 00:00:00", "2020-01-01 12:00:00", "2020-01-02 00:00:00"]
        pl = plot(1:3; xticks = [1, 2], label = "a", legend = (0.2, 0.8))
        PlotsBase.prepare_output(pl)
        layout = PlotsBase.plotly_layout(pl)
        @test layout[:xaxis][:tickmode] == "array" && layout[:xaxis][:tickvals] == [1, 2]
        @test layout[:legend][:xanchor] == "left" && layout[:legend][:x] < layout[:legend][:y]
        # a series colored by its values gets an extra trace for its colorbar
        @test length(PlotsBase.plotly_series(plot(1:3; line_z = 1:3))) == 3
        @test length(PlotsBase.plotly_series(plot(Shape([0, 1, 1], [0, 0, 1]); fill_z = 1))) == 2
    end
end

@testset "Plotly labels contour levels with their values for texts (#4531)" begin
    with(:plotly) do
        pl = contour(1:3, 1:3, (x, y) -> x + y; contour_labels = l -> "z=$l")
        @test first(PlotsBase.plotly_series(pl))[:contours][:showlabels]
    end
end

@testset "Plotly flips axes with native ticks" begin
    with(:plotly) do
        layout(pl) = (PlotsBase.prepare_output(pl); PlotsBase.plotly_layout(pl))
        l = layout(plot(1:3; ticks = :native, flip = true))
        for k in (:xaxis, :yaxis)
            @test l[k][:autorange] == "reversed" && !haskey(l[k], :range)
        end
        # given limits are a range, which is reversed itself
        ax = layout(plot(1:3; xticks = :native, xlims = (0, 4), xflip = true))[:xaxis]
        @test ax[:range] == (4, 0) || ax[:range] == [4, 0]
        @test !haskey(ax, :autorange)
        @test layout(plot3d(1:3, 1:3, 1:3; ticks = :native, zflip = true))[:scene][:zaxis][:autorange] == "reversed"
    end
end

@testset "Plotly draws ln and log2 axes as log axes" begin
    with(:plotly) do
        for (scale, base) in ((:ln, ℯ), (:log2, 2))
            pl = plot([1, base^4], [1, base^4]; scale, lims = (1, base^4), annotations = (base, base, "a"))
            lay = PlotsBase.plotly_layout(pl)
            for ax in (lay[:xaxis], lay[:yaxis])
                @test ax[:type] == "log"
                @test collect(ax[:range]) ≈ [0, 4log10(base)]
            end
            @test lay[:annotations][end][:x] ≈ log10(base)
        end
    end
end

Sys.isunix() && with(:plotly) do
    @testset "`scaling` by category (#2811)" begin
        dicts(; kw...) = begin
            pl = plot(1:3; lw = 2, title = "t", xguide = "x", label = "l", grid = true, kw...)
            scatter!(pl, 1:3; ms = 5, msw = 1)
            PlotsBase._update_plot_object(pl)
            PlotsBase.prepare_output(pl)
            PlotsBase.plotly_series(pl), PlotsBase.plotly_layout(pl)
        end
        series, layout = dicts()
        @test dicts(; scaling = (fonts = 1, lines = 1, markers = 1)) == (series, layout)
        @test !haskey(layout[:xaxis], :linewidth) && !haskey(layout[:xaxis], :zerolinewidth)

        s, l = dicts(; scaling = (fonts = 2,))
        @test l[:xaxis][:tickfont][:size] == 2layout[:xaxis][:tickfont][:size]
        @test l[:legend][:font][:size] == 2layout[:legend][:font][:size]
        @test l[:annotations][1][:font][:size] ≈ 2layout[:annotations][1][:font][:size] atol = 1
        @test s[1][:line][:width] == 2 && s[2][:marker][:size] == series[2][:marker][:size]
        @test s[1][:colorbar][:tickfont][:size] == 2series[1][:colorbar][:tickfont][:size]

        s, l = dicts(; scaling = (lines = 3,))
        @test s[1][:line][:width] == 6 && s[2][:marker][:line][:width] == 3
        @test l[:xaxis][:linewidth] == 3 && l[:xaxis][:tickwidth] == 3 && l[:legend][:borderwidth] == 3
        @test l[:xaxis][:gridwidth] == 3layout[:xaxis][:gridwidth]

        s, l = dicts(; scaling = (markers = 2,))
        @test s[2][:marker][:size] == 2series[2][:marker][:size] && l == layout
    end
end

@testset "Plotly fills shapes and paths on polar plots" begin
    with(:plotly) do
        traces(args...; kw...) = PlotsBase.plotly_series(plot(args...; proj = :polar, fillcolor = :viridis, clims = (0, 3), kw...))
        fills(t) = filter(d -> haskey(d, :fill), t)
        color = [PlotsBase.rgba_string(cgrad(:viridis)[2 / 3])]

        t = fills(traces(Shape([0, 1, 1], [0, 0.5, 1]); fill_z = 2))
        @test [d[:fill] for d in t] == ["toself"] && [d[:fillcolor] for d in t] == color

        # the outline goes back through the fill range
        t = fills(traces([0, 1, 2], [1, 1, 1]; fill = 0, fill_z = 2))
        @test [d[:fill] for d in t] == ["toself"] && [d[:fillcolor] for d in t] == color
        @test t[1][:r] == [0, 0, 0, 1, 1, 1]
    end
end
