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

@testset "gruvbox" begin
    # the axis guides of the dark theme are as light as the rest of its text
    dark = PlotThemes._gruvbox_dark.defaults
    @test dark[:fgguide] == dark[:fgtext]

    light = PlotThemes._gruvbox_light.defaults
    @test light[:fgguide] == light[:fgtext]
end
