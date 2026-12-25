using PlotThemes
using Test, PlotUtils

println('='^20 * " PlotThemes " * '='^20)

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

@testset "tokyo_night" begin
    @test :tokyo_night ∈ keys(PlotThemes._themes)
    defaults = PlotThemes._themes[:tokyo_night].defaults
    @test defaults[:bg] == colorant"#1a1b26"
    @test defaults[:fgguide] == defaults[:fgtext] == colorant"#a9b1d6"
    # the colors of the theme come first in its palette
    @test RGB.(theme_palette(:tokyo_night)[1:7]) == PlotThemes.tokyo_night_palette
end

@testset "monochrome" begin
    @test :monochrome ∈ keys(PlotThemes._themes)
    defaults = PlotThemes._themes[:monochrome].defaults
    # all series are black, and the line style is picked per series from the
    # solid/dash/dot/... cycle
    @test defaults[:palette] isa ColorPalette
    @test defaults[:linestyle] ≡ :auto
    @test only(theme_palette(:monochrome).colors.colors) == RGB(0, 0, 0)
end
