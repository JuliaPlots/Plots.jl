# compares the speed of two checkouts of this repo:
#   julia ci/speed.jl <base checkout> <pr checkout> [rounds]

# one fresh process per round: load, first plot, then repeated plots
if get(ARGS, 1, "") == "--child"
    report(name, time, bytes = NaN) = println("@speed\t", name, '\t', time, '\t', bytes)

    report("using Plots", @elapsed @eval using Plots)

    const x = rand(10)
    const png_file = tempname() * ".png"
    report("first plot", @elapsed p = plot(x))
    report("first png", @elapsed Plots.png(p, png_file))

    function repeated(name, f; samples, allocs = true)
        f()
        GC.gc()
        stats = [@timed(f()) for _ in 1:samples]
        bytes = allocs ? minimum(s -> s.bytes, stats) : NaN
        return report(name, minimum(s -> s.time, stats), bytes)
    end

    topng(f) = () -> show(devnull, MIME("image/png"), f())

    using Random

    let rng = Xoshiro(1)
        line, series = cumsum(randn(rng, 1000)), cumsum(randn(rng, 100, 20); dims = 1)
        a, b, group = randn(rng, 1000), randn(rng, 1000), rand(rng, 1:5, 1000)
        values, z = randn(rng, 10_000), rand(rng, 100, 100)
        cases = (
            "line" => () -> plot(line),
            "20 series" => () -> plot(series),
            "scatter" => () -> scatter(a, b),
            "histogram" => () -> histogram(values),
            "grouped" => () -> scatter(a, b; group),
            "heatmap" => () -> heatmap(z),
            "2x2 layout" => () -> plot(plot(line), scatter(a, b), histogram(values), heatmap(z); layout = (2, 2)),
        )
        for (name, f) in cases
            repeated("plot: $name", f; samples = 200)
            # two builds of the same code can differ by one copy of the image, so no allocations
            repeated("png: $name", topng(f); samples = 5, allocs = false)
        end
    end
    exit()
end

using Printf

const PACKAGES = ["RecipesBase", "RecipesPipeline", "PlotThemes", "PlotsBase", "Plots"]

julia(env, args) = addenv(
    `$(Base.julia_cmd()) --startup-file=no --project=$env $args`,
    "GKSwstype" => "nul", "JULIA_LOAD_PATH" => "@:@stdlib",
)

function setup(env, checkout)
    paths = [joinpath(abspath(checkout), p) for p in PACKAGES]
    code = """
    using Pkg
    Pkg.develop([PackageSpec(; path) for path in ARGS])
    Pkg.add("GR")
    Pkg.precompile()
    """
    return run(julia(env, `-e $code $paths`))
end

function measure(env)
    results = Dict{String, Tuple{Float64, Float64}}()
    order = String[]
    load = "print(\"@speed\\tusing PlotsBase, GR\\t\", @elapsed(@eval using PlotsBase, GR), \"\\tNaN\")"
    for args in (`$(@__FILE__) --child`, `-e $load`)
        for line in eachline(IOBuffer(read(julia(env, args), String)))
            startswith(line, "@speed\t") || continue
            _, name, time, bytes = split(line, '\t')
            push!(order, name)
            results[name] = (parse(Float64, time), parse(Float64, bytes))
        end
    end
    return order, results
end

fmt_time(t) = t ≥ 1 ? @sprintf("%.2f s", t) : @sprintf("%.2f ms", 1000t)
fmt_bytes(b) = isnan(b) ? "" : b ≥ 2^20 ? @sprintf("%.2f MiB", b / 2^20) : @sprintf("%.1f KiB", b / 2^10)
fmt_ratio(r) = isnan(r) ? "" : @sprintf("%.2f", r)

function table(order, base, pr)
    io = IOBuffer()
    println(io, "| case | base | PR | time ratio | ratio per round | base alloc | PR alloc | alloc ratio |")
    println(io, "|:--|--:|--:|--:|--:|--:|--:|--:|")
    for name in order
        tb, tp = [r[name][1] for r in base], [r[name][1] for r in pr]
        ab, ap = minimum(r -> r[name][2], base), minimum(r -> r[name][2], pr)
        lo, hi = extrema(tp ./ tb)
        cells = (
            name, fmt_time(minimum(tb)), fmt_time(minimum(tp)), fmt_ratio(minimum(tp) / minimum(tb)),
            "$(fmt_ratio(lo)) to $(fmt_ratio(hi))", fmt_bytes(ab), fmt_bytes(ap), fmt_ratio(ap / ab),
        )
        println(io, "| ", join(cells, " | "), " |")
    end
    return String(take!(io))
end

function main(base_dir, pr_dir, rounds = "3")
    mktempdir() do tmp
        envs = joinpath(tmp, "base"), joinpath(tmp, "pr")
        setup_time = @elapsed begin
            foreach(setup, envs, (base_dir, pr_dir))
            foreach(measure, envs)  # warm up the file system cache
        end
        results = [Dict{String, Tuple{Float64, Float64}}[] for _ in envs]
        order = String[]
        measure_time = @elapsed for round in 1:parse(Int, rounds)
            # alternate which goes first, so that a drift of the machine does not favor one side
            for i in (isodd(round) ? (1, 2) : (2, 1))
                order, result = measure(envs[i])
                push!(results[i], result)
            end
            @info "round $round/$rounds done"
        end
        report = """
        ### Speed, $VERSION, best of $rounds rounds

        $(table(order, results...))
        Ratios are PR / base, above 1 is slower or allocates more. Timings on shared runners are noisy.
        """
        println(report)
        summary = get(ENV, "GITHUB_STEP_SUMMARY", "")
        isempty(summary) || open(io -> write(io, report), summary, "a")
        @info "done" setup_time measure_time
    end
    return
end

main(ARGS...)
