const PLOTSBASE_DEFAULTS = Dict(:theme => :wong2, :font_family => :palantino)
PlotsBase._plots_theme_defaults()

@testset "Loading theme" begin
    pl = plot(1:5)
    @test pl[1][1][:seriescolor] == RGBA(colorant"black")
    @test PlotsBase.guidefont(pl[1][:xaxis]).family == "palantino"
end

empty!(PLOTSBASE_DEFAULTS)
PlotsBase._plots_theme_defaults()

@testset "default" begin
    default(fillrange = 0)
    @test PlotsBase._series_defaults[:fillrange] == 0
    pl = plot(1:5)
    @test pl[1][1][:fillrange] == 0
    @test_nowarn default(legendfont = font(5))
    pl = plot(1:5)
    @test pl[1][:legend_font_size] == 5
    default()
end

@userplot RecipeDefaultPlot
@recipe function f(::RecipeDefaultPlot; factor::Real = 1)
    linewidth --> 7
    factor .* [1, 2, 3]
end

@testset "a default of a recipe keyword" begin
    y(pl) = pl[1][1][:y]
    @test_throws ErrorException default(factor = 2)
    default(; check = false, factor = 2, linewidth = 3)
    @test default(:linewidth) == 3  # an attribute is set as without `check`
    @test y(recipedefaultplot()) == [2, 4, 6]
    @test y(recipedefaultplot(factor = 5)) == [5, 10, 15]
    pl = @test_nowarn plot(1:3)  # other plots do not get it
    @test !haskey(pl[1][1][:extra_kwargs], :factor)
    default(; check = false, factor = "a")
    @test_throws TypeError recipedefaultplot()
    default()
    @test y(recipedefaultplot()) == [1, 2, 3]
    default(; check = false, factor = 2)
    theme(:default)
    @test y(recipedefaultplot()) == [1, 2, 3]
end

@testset "a row given to default" begin
    # one value per series or subplot, as when given to the plot, github.com/JuliaPlots/Plots.jl/issues/3496
    default(label = ["a" "b"], markersize = [2 6], title = ["A" "B"], xlims = [(0, 1) (0, 2)])
    pl = scatter(rand(3, 2); layout = 2)
    @test [s[:label] for s in pl.series_list] == ["a", "b"]
    @test [s[:markersize] for s in pl.series_list] == [2, 6]
    @test [sp[:title] for sp in pl.subplots] == ["A", "B"]
    @test [sp[:xaxis][:lims] for sp in pl.subplots] == [(0, 1), (0, 2)]
    default()
end

@testset "reset the legend defaults" begin
    # the legend attributes are added after the others, and `default()` and `theme` reset them too
    Commons = PlotsBase.Commons
    @test all(keys(d) ⊆ keys(i) for (d, i) in zip(Commons._all_defaults, Commons._initial_defaults))
    @test keys(Commons._axis_defaults) ⊆ keys(Commons._initial_axis_defaults)

    default(legend_position = :outertopright, legend_title = "title", legend_column = 2)
    default()
    pl = plot(1:5)
    @test pl[1][:legend_position] ≡ :best
    @test pl[1][:legend_title] ≡ nothing
    @test pl[1][:legend_column] == 1

    # a dark theme has white legend text, a white legend frame and a gradient of its own
    theme(:dark)
    theme(:default)
    @test PlotsBase.cgrad() == PlotsBase.cgrad(PlotsBase._default_gradient)
    pl = plot(1:5)
    @test pl[1][:legend_font_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
    @test pl[1][:legend_title_font_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
    @test pl[1][:legend_foreground_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
end

@testset "a plot keeps the axis defaults it was made with" begin
    sizes(pl) = (pl[1][:title_font_size], pl[1][:xaxis][:guide_font_size], pl[1][:xaxis][:tick_font_size])
    pl = with(() -> plot(1:3), scalefonts = 2)
    @test sizes(pl) == (28, 22, 16)
    default(xguidefontsize = 30)
    pl = plot(1:3)
    default()
    @test sizes(pl) == (14, 30, 8)
    @test sizes(plot(1:3)) == (14, 11, 8)
end

@testset "a plot keeps the size it was made with" begin
    pl = with(() -> plot(1:3), size = (300, 200))
    @test pl[:size] == (300, 200)
    plot!(pl, 1:3)
    @test pl[:size] == (300, 200)
    default(size = (500, 300))
    pl = plot(1:3)
    default()
    @test pl[:size] == (500, 300)
    @test plot(pl, plot(1:3))[:size] == (600, 400)
end

@testset "Legend defaults" begin
    pl = plot()
    @test pl[1][:legend_font_family] == "sans-serif"
    @test pl[1][:legend_font_size] == 8
    @test pl[1][:legend_font_halign] ≡ :hcenter
    @test pl[1][:legend_font_valign] ≡ :vcenter
    @test pl[1][:legend_font_rotation] == 0.0
    @test pl[1][:legend_font_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
    @test pl[1][:legend_position] ≡ :best
    @test pl[1][:legend_title] ≡ nothing
    @test pl[1][:legend_title_font_family] == "sans-serif"
    @test pl[1][:legend_title_font_size] == 11
    @test pl[1][:legend_title_font_halign] ≡ :hcenter
    @test pl[1][:legend_title_font_valign] ≡ :vcenter
    @test pl[1][:legend_title_font_rotation] == 0.0
    @test pl[1][:legend_title_font_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
    @test pl[1][:legend_background_color] == RGBA{Float64}(1.0, 1.0, 1.0, 1.0)
    @test pl[1][:legend_foreground_color] == RGB{Colors.N0f8}(0.0, 0.0, 0.0)
end

@testset "Legend API" begin
    pl = plot(;
        legendfontfamily = "serif",
        legendfontsize = 12,
        legendfonthalign = :left,
        legendfontvalign = :top,
        legendfontrotation = 1,
        legendfontcolor = :red,
        legend = :outertopleft,
        legendtitle = "The legend",
        legendtitlefontfamily = "helvetica",
        legendtitlefontsize = 3,
        legendtitlefonthalign = :right,
        legendtitlefontvalign = :bottom,
        legendtitlefontrotation = -5.2,
        legendtitlefontcolor = :blue,
        background_color_legend = :cyan,
        foreground_color_legend = :green,
    )
    @test pl[1][:legend_font_family] == "serif"
    @test pl[1][:legend_font_size] == 12
    @test pl[1][:legend_font_halign] ≡ :left
    @test pl[1][:legend_font_valign] ≡ :top
    @test pl[1][:legend_font_rotation] == 1.0
    @test pl[1][:legend_font_color] ≡ :red
    @test pl[1][:legend_position] ≡ :outertopleft
    @test pl[1][:legend_title] == "The legend"
    @test pl[1][:legend_title_font_family] == "helvetica"
    @test pl[1][:legend_title_font_size] == 3
    @test pl[1][:legend_title_font_halign] ≡ :right
    @test pl[1][:legend_title_font_valign] ≡ :bottom
    @test pl[1][:legend_title_font_rotation] == -5.2
    @test pl[1][:legend_title_font_color] ≡ :blue
    @test pl[1][:legend_background_color] == RGBA{Float64}(0.0, 1.0, 1.0, 1.0)
    @test pl[1][:legend_foreground_color] ==
        RGBA{Float64}(0.0, 0.5019607843137255, 0.0, 1.0)

    #remember settings
    plot(legend_font_size = 20)
    sp = plot!(label = "R")[1]
    @test PlotsBase.legendfont(sp).pointsize == 20

    #setting whole font
    sp = plot(
        1:5,
        legendfont = font(12),
        legend_font_halign = :left,
        foreground_color_subplot = :red,
    )[1]
    @test PlotsBase.legendfont(sp).pointsize == 12
    @test PlotsBase.legendfont(sp).halign ≡ :left
    # match mechanism: a font with no color of its own follows the foreground
    @test sp[:legend_font_color] == RGBA(colorant"red")
    @test PlotsBase.legendfont(sp).color == RGBA(colorant"red")
    @test sp[:foreground_color_subplot] == RGBA(colorant"red")
    sp = plot(1:5; legendfont = font(12, :black), foreground_color_subplot = :red)[1]
    @test PlotsBase.legendfont(sp).color == colorant"black"

    # magic invocation
    @test_nowarn sp = plot(; legendfont = 12)[1]
    @test sp[:legend_font_size] == 12
    @test PlotsBase.legendfont(sp).pointsize == 12
end
