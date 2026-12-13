using PlotThemes
using Test, PlotUtils

@testset "basics" begin
    @test :sand ∈ keys(PlotThemes._themes)

    palette = theme_palette(:wong)
    @test palette isa ColorPalette

    thm = PlotTheme(PlotThemes._dark; palette)
    @test thm isa PlotTheme

    add_theme(:custom, thm)
    @test theme_palette(:custom) == palette
end

@testset "tokyo_night" begin
    @test :tokyo_night ∈ keys(PlotThemes._themes)
    defaults = PlotThemes._themes[:tokyo_night].defaults
    @test defaults[:bg] == colorant"#1a1b26"
    @test defaults[:fgguide] == defaults[:fgtext] == colorant"#a9b1d6"
    # the colors of the theme come first in its palette
    @test RGB.(theme_palette(:tokyo_night)[1:7]) == PlotThemes.tokyo_night_palette
end
