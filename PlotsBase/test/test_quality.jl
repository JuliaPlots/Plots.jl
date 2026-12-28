@testset "Auto QUality Assurance" begin
    # JuliaTesting/Aqua.jl/issues/77
    # :CondaPkg stale deps show up when running CI
    Aqua.test_all(
        PlotsBase;
        stale_deps = (; ignore = [:Colors, :Contour, :LaTeXStrings, :Latexify, :CondaPkg, :Pkg]),
        persistent_tasks = false,
        ambiguities = false,
        piracies = false,
    )
    Aqua.test_ambiguities(PlotsBase; exclude = [RecipesBase.apply_recipe])  # FIXME: remaining ambiguities
end

# `Pkg.test` of an installed package fails on `[sources]` there, as the sibling directories are missing
@testset "test projects have no sources" begin
    root = normpath(@__DIR__, "..", "..")
    packages = (
        "RecipesBase", "RecipesPipeline", "PlotThemes", "PlotsBase", "Plots", "StatsPlots",
        "GraphRecipes",
    )
    for package in packages
        project = joinpath(root, package, "test", "Project.toml")
        if isfile(project)
            @test !haskey(PlotsBase.TOML.parsefile(project), "sources")
        end
    end
end
