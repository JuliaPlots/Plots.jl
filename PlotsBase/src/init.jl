using Scratch: @get_scratch!
using REPL

# use a fixed version of Plotly instead of the latest one for stable dependency
# see github.com/JuliaPlots/Plots.jl/pull/2779
const _plotly_version = v"2.35.2"  # must match https://github.com/JuliaPlots/PlotlyJS.jl/blob/master/deps/plotly_cdn_version.jl
const _plotly_cdn_url = "https://cdn.jsdelivr.net/npm/plotly.js-dist-min@$_plotly_version/plotly.min.js"
const _plotly_local_file_path = Ref{Union{Nothing, String}}(nothing)

_plots_defaults() =
if isdefined(Main, :PLOTSBASE_DEFAULTS)
    copy(Dict{Symbol, Any}(Main.PLOTSBASE_DEFAULTS))
else
    Dict{Symbol, Any}()
end

function _plots_theme_defaults()
    user_defaults = _plots_defaults()
    return theme(pop!(user_defaults, :theme, :default); user_defaults...)
end

function _plots_plotly_defaults()
    if Base.get_bool_env("PLOTSBASE_HOST_DEPENDENCY_LOCAL", false)
        fn = joinpath(@get_scratch!("plotly"), "plotly-$_plotly_version.min.js")
        isfile(fn) || Downloads.download(_plotly_cdn_url, fn)
        _plotly_local_file_path[] = fn
    end
    return
end

function __init__()
    _plots_theme_defaults()
    _plots_plotly_defaults()

    insert!(
        Base.Multimedia.displays,
        findlast(
            x -> x isa Base.TextDisplay || x isa REPL.REPLDisplay,
            Base.Multimedia.displays,
        ) + 1,
        PlotsDisplay(),
    )

    atreplinit(
        i -> begin
            while PlotsDisplay() in Base.Multimedia.displays
                popdisplay(PlotsDisplay())
            end
            insert!(
                Base.Multimedia.displays,
                findlast(x -> x isa REPL.REPLDisplay, Base.Multimedia.displays) + 1,
                PlotsDisplay(),
            )
        end,
    )

    return nothing
end

# from github.com/JuliaPackaging/Preferences.jl/blob/master/README.md:
# "Preferences that are accessed during compilation are automatically marked as compile-time preferences"
# ==> this must always be done during precompilation, otherwise
# the cache will not invalidate when preferences change
const DEFAULT_BACKEND =
    lowercase(Preferences.load_preference(PlotsBase, "default_backend", "gr"))

# environment variable preempts the `Preferences` based mechanism
default_backend_name() =
    get(ENV, "PLOTSBASE_DEFAULT_BACKEND", DEFAULT_BACKEND) |> lowercase |> Symbol

default_backend() = backend(default_backend_name())

function set_default_backend!(
        backend::Union{Nothing, AbstractString, Symbol} = nothing;
        force = true,
        kw...,
    )
    if backend ≡ nothing
        Preferences.delete_preferences!(PlotsBase, "default_backend"; force, kw...)
    else
        # NOTE: `_check_installed` already throws a warning
        if (value = lowercase(string(backend))) |> PlotsBase._check_installed ≢ nothing
            Preferences.set_preferences!(
                PlotsBase,
                "default_backend" => value;
                force,
                kw...,
            )
        end
    end
    return nothing
end

function diagnostics(io::IO = stdout)
    origin = if Preferences.has_preference(PlotsBase, "default_backend")
        "`Preferences`"
    elseif haskey(ENV, "PLOTSBASE_DEFAULT_BACKEND")
        "environment variable"
    else
        "fallback"
    end
    if (be = backend_name()) ≡ :none
        @info "no `PlotsBase` backends currently initialized"
    else
        pkg_name = string(PlotsBase.backend_package_name(be))
        @info "selected `PlotsBase` backend: $pkg_name, from $origin"
        _with_pkg() do Pkg
            Pkg.status(
                ["PlotsBase", "RecipesBase", "RecipesPipeline", pkg_name];
                mode = Pkg.PKGMODE_MANIFEST,
                io,
            )
        end
    end
    return nothing
end

# COV_EXCL_START
macro precompile_backend(backend_package)
    abstract_backend = Symbol(backend_package, :Backend)
    return quote
        PrecompileTools.@setup_workload begin
            using PlotsBase  # for extensions
            using Base.CoreLogging: NullLogger, current_logger, with_logger
            backend($abstract_backend())
            __init__()  # call extension module init !!
            @debug PlotsBase.backend_package_name()
            n = if (val = get(ENV, "PLOTSBASE_NUM_PRECOMPILE", nothing)) ≢ nothing
                parse(Int, val)
            else
                length(PlotsBase._examples)
            end
            imports = sizehint!(Expr[], n)
            examples = sizehint!(Expr[], 10n)
            scratch_dir = mktempdir(PlotsBase.tmpdir_name())
            for i in setdiff(
                    1:n,
                    PlotsBase._backend_skips[backend_name()],
                    PlotsBase._animation_examples,
                )
                PlotsBase._examples[i].external && continue
                (imp = PlotsBase._examples[i].imports) ≡ nothing ||
                    push!(imports, PlotsBase.replace_module(imp))
                func = gensym(string(i))
                push!(
                    examples,
                    quote
                        $func() = begin  # evaluate each example in a local scope
                            if backend_name() ≡ :pythonplot
                                return  # FIXME: __init__ failure with PythonPlot
                            end
                            @debug $i
                            $(PlotsBase._examples[i].exprs)
                            $(i in PlotsBase._drawn_examples) || return
                            fn = tempname($scratch_dir)
                            pl = current()
                            show(devnull, pl)
                            if backend_name() ≡ :plotlyjs
                                show(PipeBuffer(), MIME"text/html"(), pl)
                                show(PipeBuffer(), MIME"application/vnd.plotly.v1+json"(), pl)
                                plotlyjs_syncplot(pl)
                                return  # image export starts a Kaleido process, which hangs precompilation
                            end
                            if backend_name() ≡ :pgfplotsx
                                # not loaded automatically while precompiling this extension
                                pgfx = Base.UUID("8314cec4-20b6-5062-9cdb-752b83310925")
                                Base.require(Base.PkgId(Base.uuid5(pgfx, "ColorsExt"), "ColorsExt"))
                                show(PipeBuffer(), MIME"application/x-tex"(), pl)
                                return
                            end
                            if backend_name() ≡ :typst
                                # compiling it would download a Typst package
                                show(devnull, MIME"text/vnd.typst"(), pl)
                                return
                            end
                            if backend_name() ≡ :unicodeplots
                                savefig(pl, "$fn.txt")
                                return
                            end
                            if showable(MIME"image/png"(), pl)
                                savefig(pl, "$fn.png")
                            end
                            if showable(MIME"application/pdf"(), pl)
                                savefig(pl, "$fn.pdf")
                            end
                            if showable(MIME"image/svg+xml"(), pl)
                                show(PipeBuffer(), MIME"image/svg+xml"(), pl)
                            end
                            nothing
                        end
                        $func()
                    end,
                )
            end
            # users only see the warnings of the examples when debugging, e.g. with `JULIA_DEBUG=PlotsBase`
            logger = haskey(ENV, "JULIA_DEBUG") ? current_logger() : NullLogger()
            PrecompileTools.@compile_workload begin
                withenv("GKSwstype" => "nul", "MPLBACKEND" => "agg") do
                    eval.(imports)
                    with_logger(() -> eval.(examples), logger)
                    if backend_name() ≠ :pythonplot  # FIXME: __init__ failure with PythonPlot
                        PlotsBase.closeall()  # required for `Gaston` not to deadlock for example
                    end
                    PlotsBase.CURRENT_PLOT.nullableplot = nothing
                end
            end
        end
    end |> esc
end
# COV_EXCL_STOP
