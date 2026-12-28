@testset "Auto QUality Assurance" begin
    # JuliaTesting/Aqua.jl/issues/77
    # :CondaPkg stale deps show up when running CI
    Aqua.test_all(
        PlotsBase;
        stale_deps = (; ignore = [:Colors, :Contour, :LaTeXStrings, :Latexify, :CondaPkg, :Pkg]),
        persistent_tasks = false,
        ambiguities = false,
        deps_compat = false,  # FIXME: fails `CondaPkg`
        piracies = false,
    )
    Aqua.test_ambiguities(PlotsBase; exclude = [RecipesBase.apply_recipe])  # FIXME: remaining ambiguities
end

# `Pkg.test` of an installed package has no sibling directories
@testset "test sources stay inside their package" begin
    root = normpath(@__DIR__, "..", "..")
    packages = (
        "RecipesBase", "RecipesPipeline", "PlotThemes", "PlotsBase", "Plots", "StatsPlots",
        "GraphRecipes",
    )
    for package in packages
        test = joinpath(root, package, "test")
        if !isfile(joinpath(test, "Project.toml"))
            continue
        end
        project = PlotsBase.TOML.parsefile(joinpath(test, "Project.toml"))
        for (name, source) in get(project, "sources", Dict())
            path = relpath(normpath(test, source["path"]), joinpath(root, package))
            @test !startswith(path, "..")
        end
    end
end
