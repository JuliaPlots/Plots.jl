ci_tol() =
if Sys.islinux()
    is_pkgeval() ? "1e-2" : "1e-3"
elseif Sys.isapple()
    "1e-3"
else
    "1e-1"
end

const TESTS_MODULE = Module(:PlotsBaseTestModule)
const PLOTSBASE_IMG_TOL =
    parse(Float64, get(ENV, "PLOTSBASE_IMG_TOL", is_ci() ? ci_tol() : "1e-5"))

Base.eval(TESTS_MODULE, :(using Random, StableRNGs, PlotsBase))

# compared in addition to GR, set by one CI job only since rendering takes time
const REFERENCE_BACKENDS = Symbol.(split(get(ENV, "PLOTSBASE_REFERENCE_BACKENDS", ""), ",", keepempty = false))

assets_path(args...) = normpath(@__DIR__, "..", "..", "assets", "PlotsBase", args...)

function reference_file(backend::String, version, i)
    # NOTE: keep ref[...].png naming consistent with `PlotDocs`
    refdir = assets_path(backend)
    versions = isdir(refdir) ? readdir(refdir) : String[]
    fn = PlotsBase.ref_name(i) * ".png"
    reffn = assets_path(backend, string(version), fn)
    for ver in sort(VersionNumber.(versions), rev = true)
        if (tmpfn = assets_path(backend, string(ver), fn)) |> isfile
            reffn = tmpfn
            break
        end
    end
    return reffn
end

# `VisualRegressionTests` can't compare images with an alpha channel, which `matplotlib` always writes
function flatten_png(fn)
    img = load(fn)
    eltype(img) <: TransparentColor || return
    return save(fn, map(c -> weighted_color_mean(alpha(c), color(c), colorant"white"), img))
end

function image_comparison_tests(
        pkg::Symbol,
        idx::Int;
        debug = false,
        popup = !is_ci(),
        sigma = [1, 1],
        tol = 1.0e-2,
    )
    example = PlotsBase._examples[idx]
    @info "Testing plot: $pkg:$idx:$(example.header)"

    ver = let ver = PlotsBase._version
        VersionNumber(ver.major, ver.minor)  # omit patch on purpose
    end
    reffn = reference_file(string(pkg), ver, idx)
    newfn = assets_path(string(pkg), string(ver), PlotsBase.ref_name(idx) * ".png")

    imports = something(example.imports, :())
    exprs = quote
        PlotsBase.Commons.debug!($debug)
        backend($(QuoteNode(pkg)))
        theme(:default)
        rng = StableRNG(PlotsBase.SEED)
        $(PlotsBase.replace_rand(example.exprs))
    end
    @debug imports exprs

    func = function (fn)
        Base.eval.(Ref(TESTS_MODULE), (imports, exprs, :(PlotsBase.png($fn))))
        return flatten_png(fn)
    end
    return test_images(
        VisualTest(func, reffn),
        newfn = newfn,
        popup = popup,
        sigma = sigma,
        tol = tol,
    )
end

# keep a rendered image which differs from its reference, laid out as in `assets`
function save_rendered(result)
    out = get(ENV, "PLOTSBASE_REFERENCE_OUTPUT", "")
    isempty(out) && return
    fn = joinpath(out, relpath(result.refFilename, assets_path()))
    mkpath(dirname(fn))
    return cp(result.testFilename, fn, force = true)
end

function image_comparison_facts(
        pkg::Symbol;
        skip = [],          # skip these examples (int index)
        broken = [],        # known broken examples (int index)
        only = nothing,     # limit to these examples (int index)
        debug = false,      # print debug information ?
        sigma = [1, 1],     # number of pixels to "blur"
        tol = 1.0e-2,         # acceptable error (percent)
    )
    # without any reference images the examples only render, so that the first ones can be taken from CI
    has_references = isdir(assets_path(string(pkg)))
    for i in setdiff(1:length(PlotsBase._examples), skip)
        if only ≡ nothing || i in only
            test = image_comparison_tests(pkg, i; debug, sigma, tol)
            success(test) || save_rendered(test)
            if i ∈ broken
                @test_broken success(test)
            elseif is_auto()
                nothing
            elseif !has_references
                @test_skip success(test)
            else
                @test success(test)
            end
        end
    end
    return
end

## Uncomment the following lines to update reference images for different backends
#=

with(:gr) do
    image_comparison_facts(:gr, tol = PLOTSBASE_IMG_TOL, skip = PlotsBase._backend_skips[:gr])
end

with(:plotlyjs) do
    image_comparison_facts(:plotlyjs, tol = PLOTSBASE_IMG_TOL, skip = PlotsBase._backend_skips[:plotlyjs])
end

with(:pgfplotsx) do
    image_comparison_facts(:pgfplotsx, tol = PLOTSBASE_IMG_TOL, skip = PlotsBase._backend_skips[:pgfplotsx])
end
=#

@testset "$pkg - reference images" for pkg in [:gr; REFERENCE_BACKENDS]
    with(pkg) do
        # NOTE: use `ENV["VISUAL_REGRESSION_TESTS_AUTO"] = true;` to automatically replace reference images
        @test backend() == PlotsBase.backend_instance(pkg)
        @test backend_name() ≡ pkg
        image_comparison_facts(
            pkg,
            tol = PLOTSBASE_IMG_TOL,
            skip = vcat(PlotsBase._backend_skips[pkg], pkg ≡ :gr ? skipped_examples : Int[]),
            broken = pkg ≡ :gr ? broken_examples : Int[],
        )
    end
end
