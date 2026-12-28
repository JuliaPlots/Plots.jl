const _default_supported_syms = :attr, :seriestype, :marker, :style, :scale

_f1_sym(sym::Symbol) = Symbol("is_$(sym)_supported")  # COV_EXCL_LINE
_f2_sym(sym::Symbol) = Symbol("supported_$(sym)s")  # COV_EXCL_LINE

struct NoneBackend <: AbstractBackend end

backend_name(::NoneBackend) = :none  # COV_EXCL_LINE
should_warn_on_unsupported(::NoneBackend) = false  # COV_EXCL_LINE

for sym in _default_supported_syms
    @eval begin
        $(_f1_sym(sym))(::NoneBackend, $sym::Symbol) = true  # COV_EXCL_LINE
        $(_f2_sym(sym))(::NoneBackend) = Commons.$(Symbol("_all_$(sym)s"))
    end
end

_display(::Plot{NoneBackend}) =
    @maxlog_warn "No backend activated yet. Load the backend library and call the activation function to do so.\nE.g. `import GR; gr()` activates the GR backend."

const _backendSymbol = Dict{DataType, Symbol}(NoneBackend => :none)
const _backendType = Dict{Symbol, DataType}(:none => NoneBackend)
const _extensionModule = Dict{Symbol, Module}()
const _backend_packages = (unicodeplots = :UnicodePlots, pythonplot = :PythonPlot, pgfplotsx = :PGFPlotsX, plotlyjs = :PlotlyJS, gaston = :Gaston, plotly = nothing, none = nothing, hdf5 = :HDF5, gr = :GR, typst = :Typst_jll)
const _supported_backends = keys(_backend_packages)
const _initialized_backends = Set([:none])

"""
    register_extension(mod::Module)

Record an extension module so `PlotsBase` can reach into it by name. An extension calls this
from its `__init__`; the backend ones get it from `@extension_static`.
"""
register_extension(mod::Module) = _extensionModule[nameof(mod)] = mod

"the registered extension module named `name`, or `nothing` if it is not loaded"
extension(name::Symbol) = get(_extensionModule, name, nothing)

# `Pkg` is loaded on first use, as it takes a noticeable part of the load time
function _with_pkg(f)
    Pkg = Base.require(Base.PkgId(Base.UUID("44cfe95a-1eb2-52ea-b672-e2afdf69b78f"), "Pkg"))
    return Base.invokelatest(f, Pkg)
end

function _check_installed(pkg::Union{Module, AbstractString, Symbol}; warn = true)
    name = Symbol(lowercase(string(pkg)))
    if warn && !haskey(_backend_packages, name)
        @maxlog_warn "backend `$name` is not compatible with `PlotsBase`."
        return
    end
    pkg = get(_backend_packages, name, pkg)  # lowercase -> CamelCase
    pkg ≡ nothing && return pkgversion(PlotsBase)  # `plotly` needs no package
    pkg_str = string(pkg)
    # check supported
    if warn && !haskey(_compat, pkg_str)
        @maxlog_warn "package `$pkg_str` is not compatible with `PlotsBase`."  # COV_EXCL_LINE
        return  # COV_EXCL_LINE
    end
    # check installed
    version = if (pkg_id = Base.identify_package(pkg_str)) ≡ nothing
        nothing
    else
        _with_pkg(Pkg -> get(Pkg.dependencies(), pkg_id.uuid, (; version = nothing)).version)
    end
    version ≡ nothing && @maxlog_warn "package `$pkg_str` is not installed."
    return version
end

_create_backend_figure(::Plot) = nothing
_initialize_subplot(::Plot, ::Subplot) = nothing

_series_added(::Plot, ::Series) = nothing
_series_updated(::Plot, ::Series) = nothing

_before_layout_calcs(plt::Plot) = nothing

title_padding(sp::Subplot) =
    isempty(sp[:title]) ? 0mm : sp[:title_font_size] * get_category_scaling(sp, :fonts) * pt + sp[:title_gap]
guide_padding(axis::Axis) =
    isempty(PlotsBase.get_guide(axis)) ? 0mm : axis[:guide_font_size] * get_category_scaling(first(axis.sps), :fonts) * pt

closeall(::AbstractBackend) = nothing

mutable struct CurrentBackend
    name::Symbol
    instance::AbstractBackend
end

@inline backend_type(name::Symbol) = _backendType[name]
@inline backend_instance(name::Symbol) = backend_type(name)()
@inline backend(type::Type{<:AbstractBackend}) = backend(type())

CurrentBackend(name::Symbol) = CurrentBackend(name, backend_instance(name))

const CURRENT_BACKEND = CurrentBackend(:none)

"returns the current plotting package backend. Initializes package on first call."
@inline backend() = CURRENT_BACKEND.instance

"returns a list of supported backends."
@inline backends() = _supported_backends

"""
    backend_name()

The name of the current backend, such as `:gr`.
"""
@inline backend_name() = CURRENT_BACKEND.name
@inline backend_package_name(name::Symbol = backend_name()) =
    get(_backend_packages, name, nothing)

# Traits to be implemented by the extensions
backend_name(::AbstractBackend) = @info "`backend_name(::Backend) not implemented."
backend_package_name(::AbstractBackend) =
    @info "`backend_package_name(::Backend) not implemented."

"set the plot backend."
function backend(instance::AbstractBackend)
    name = backend_name(instance)
    if name ∈ _supported_backends
        CURRENT_BACKEND.name = name
        CURRENT_BACKEND.instance = instance
    else
        @error "Unsupported backend $name"
    end
    return instance
end

backend(name::Symbol) =
if name ∈ _supported_backends
    if name ∈ _initialized_backends
        backend(backend_type(name))
    else
        pkg_name = backend_package_name(name)
        @maxlog_warn "`:$name` is not initialized, import it first to trigger the extension --- e.g. `$(pkg_name ≡ nothing ? "" : "import $pkg_name; ")$name()`." _id = Symbol(:not_initialized_, name)
        backend()
    end
else
    @error "Unsupported backend $name"
end

function get_backend_module(pkg_name::Symbol)
    ext = extension(Symbol(pkg_name, :Ext))
    concrete_backend = if ext ≡ nothing
        @error "Extension $pkg_name is not loaded yet, run `import $pkg_name` to load it"
        nothing
    else
        ext.get_concrete_backend()
    end
    return ext, concrete_backend
end

# create backend init functions by hand as the corresponding structs do not exist yet
for be in _supported_backends
    pkg = _backend_packages[be]
    how = if pkg ≡ nothing
        "It needs no package."
    elseif be ≡ :gr
        "`using Plots` loads its package, `GR`."
    else
        "Its package has to be loaded first, as `import $pkg`."
    end
    doc = """
        $be(; kw...)

    Select the `:$be` backend, and set `kw` as defaults, as `default(; kw...)` does.
    $how
    """
    @eval begin
        @doc $doc function $be(; kw...)
            default(; reset = false, kw...)
            return backend(Symbol($be))
        end
        export $be
    end
end

# create the various `is_xxx_supported` and `supported_xxxs` methods
# these methods should be overloaded (dispatched) by each backend in its init_code
for sym in _default_supported_syms
    f1 = _f1_sym(sym)
    f2 = _f2_sym(sym)
    @eval begin
        $f1(::AbstractBackend, $sym) = false  # COV_EXCL_LINE
        $f1(be::AbstractBackend, $sym::AbstractVector) = all(v -> $f1(be, v), $sym)
        $f1($sym) = $f1(backend(), $sym)
        $f2(be::AbstractBackend) = filter(v -> $f1(be, v), Commons.$(Symbol("_all_$(sym)s")))
        $f2() = $f2(backend())
    end
end

# COV_EXCL_START
function backend_defines(be_type::Symbol, be::Symbol)
    be_sym = QuoteNode(be)
    blk = Expr(
        :block,
        :(get_concrete_backend() = $be_type),
        :(PlotsBase.backend_name(::$be_type)::Symbol = $be_sym),
        :(
            PlotsBase.backend_package_name(::$be_type)::Symbol =
                PlotsBase.backend_package_name($be_sym)
        ),
    )
    #=
    Overload (dispatch) abstract `is_xxx_supported` and `supported_xxxs` methods,
    results in:
        PlotsBase.is_attr_supported(::GRbackend, attrname) -> Bool
        ...
        PlotsBase.supported_attrs(::GRbackend) -> ::Vector{Symbol}
        ...
        PlotsBase.supported_scales(::GRbackend) -> ::Vector{Symbol}
    =#
    for sym in _default_supported_syms
        be_syms = Symbol("_$(be)_$(sym)s")
        push!(
            blk.args,
            :(PlotsBase.$(_f1_sym(sym))(::$be_type, $sym::Symbol)::Bool = $sym in $be_syms),
            :(PlotsBase.$(_f2_sym(sym))(::$be_type)::Vector = sort!(collect($be_syms))),
        )
    end
    return blk
end
# COV_EXCL_STOP

"extra init step for an extension"
extension_init(::AbstractBackend) = nothing

"generate extension `__init__` function, and common defines"
macro extension_static(be_type, be)
    be_sym = QuoteNode(be)
    return quote
        $(PlotsBase.backend_defines(be_type, be))
        function __init__()
            PlotsBase._backendType[$be_sym] = $be_type
            PlotsBase._backendSymbol[$be_type] = $be_sym
            PlotsBase.register_extension(@__MODULE__)
            push!(PlotsBase._initialized_backends, $be_sym)
            ccall(:jl_generating_output, Cint, ()) == 1 && return
            PlotsBase.extension_init($be_type())  # runtime init, incompatible with precompilation
            # activate the default backend as soon as its package is loaded
            PlotsBase.backend_name() ≡ :none && PlotsBase.default_backend_name() ≡ $be_sym && PlotsBase.default_backend()
            return @debug $("Initialized $be_type in PlotsBase; run `$be()` to activate it.")
        end
    end |> esc
end

should_warn_on_unsupported(::AbstractBackend) = _plot_defaults[:warn_on_unsupported]

# whether the backend reads `k`, a keyword that is not an attribute, from `extra_kwargs`
is_extra_kwarg_supported(::AbstractBackend, k) = false  # COV_EXCL_LINE

const _already_warned = Dict{Symbol, Set{Symbol}}()
function warn_on_unsupported_attrs(plt::Plot, plotattributes)
    pkg = plt.backend
    _to_warn = Set{Symbol}()
    bend = backend_name(pkg)
    already_warned = get!(() -> Set{Symbol}(), _already_warned, bend)
    extra_kwargs = Dict{Symbol, Any}()
    for k in PlotsBase.explicitkeys(plotattributes)
        (is_attr_supported(pkg, k) && k ∉ keys(Commons._deprecated_attributes)) && continue
        k in Commons._suppress_warnings && continue
        if ismissing(default(k))
            extra_kwargs[k] = pop_kw!(plotattributes, k)
            is_extra_kwarg_supported(pkg, k) || k in already_warned || push!(_to_warn, k)
        elseif plotattributes[k] != default(k)
            k in already_warned || push!(_to_warn, k)
        end
    end

    if !isempty(_to_warn) && get(plotattributes, :warn_on_unsupported, plt[:warn_on_unsupported])
        for k in sort!(collect(_to_warn))
            push!(already_warned, k)
            if k in keys(Commons._deprecated_attributes)
                @maxlog_warn """
                Keyword argument `$k` is deprecated.
                Please use `$(Commons._deprecated_attributes[k])` instead.
                """
            elseif haskey(extra_kwargs, k)
                @maxlog_warn "Keyword argument $k is neither an attribute nor used by $(backend_name(pkg)), so it is ignored."
            else
                @maxlog_warn "Keyword argument $k not supported with $(backend_name(pkg)).  Choose from: $(join(supported_attrs(pkg), ", "))"
            end
        end
    end
    return extra_kwargs
end

function warn_on_unsupported(plt::Plot, plotattributes)
    pkg = plt.backend
    get(plotattributes, :warn_on_unsupported, plt[:warn_on_unsupported]) || return
    is_seriestype_supported(pkg, plotattributes[:seriestype]) ||
        @maxlog_warn "seriestype $(plotattributes[:seriestype]) is unsupported with $(backend_name(pkg)). Choose from: $(supported_seriestypes(pkg))"
    uncycled(v) = v isa RecipesBase.CyclingAttribute ? v.value : v
    style, shape = uncycled(plotattributes[:linestyle]), uncycled(plotattributes[:markershape])
    is_style_supported(pkg, style) ||
        @maxlog_warn "linestyle $style is unsupported with $(backend_name(pkg)). Choose from: $(supported_styles(pkg))"
    is_marker_supported(pkg, shape) ||
        @maxlog_warn "markershape $shape is unsupported with $(backend_name(pkg)). Choose from: $(supported_markers(pkg))"
    return nothing
end

function warn_on_unsupported_scales(plt::Plot, plotattributes::AKW)
    pkg = plt.backend
    get(plotattributes, :warn_on_unsupported, plt[:warn_on_unsupported]) || return
    for k in (:xscale, :yscale, :zscale, :scale)
        haskey(plotattributes, k) || continue
        v = plotattributes[k]
        if !all(is_scale_supported.(Ref(pkg), v))
            @maxlog_warn """
            scale $v is unsupported with $(backend_name(pkg)).
            Choose from: $(supported_scales(pkg))
            """
        end
    end
    return
end
