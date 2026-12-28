module Ticks

export _has_ticks, _transform_ticks, get_minor_ticks, optimize_int_ticks
export no_minor_intervals, num_minor_intervals, ticks_type

using Base.CoreLogging: NullLogger, with_logger
using PlotUtils: PlotUtils
using ..Commons
using ..Dates

const DEFAULT_MINOR_TICKS = Ref(4)  # 4 ticks -> 5 intervals
# the time `optimize_ticks` takes grows steeply with the number of ticks asked for
const MAX_OPTIMIZED_TICKS = 50

# `PlotUtils.optimize_ticks`, run once per output for the same arguments, as linked subplots share their ticks
function optimize_ticks(smin, smax; kw...)
    ticks, viewmin, viewmax = output_cached((smin, smax, values(kw))) do
        PlotUtils.optimize_ticks(smin, smax; kw...)
    end
    return copy(ticks), viewmin, viewmax
end

# `(ticks, viewmin, viewmax)`: round ticks within `smin, smax` if `n` of them fit there. Else, with `widen`, they only fit
# the wider span `viewmin, viewmax`, which `axis_limits` expands the limits to, and without it fewer are kept within
function optimize_int_ticks(smin, smax, n::Int; scale = :identity, widen = true)
    if n > MAX_OPTIMIZED_TICKS
        return round_step_ticks(smin, smax, n, scale), smin, smax
    elseif n > 1
        # `k_min = n` would warn when there are no `n` such ticks, so the weight puts their number before anything else
        ticks, = optimize_ticks(smin, smax; k_min = 2, k_max = max(n, 3), k_ideal = n, granularity_weight = 1.0e6, scale)
        hit = length(ticks) == n && (scale ∉ _log_scales || all(isinteger, ticks))
        # `k_max = 3` gives three for `n = 2` when there are no two
        (hit || !widen) && return length(ticks) > n ? ticks[[1, end]] : ticks, smin, smax
        return optimize_ticks(smin, smax; k_min = n, k_max = n, k_ideal = n, strict_span = false, scale)
    end
    ticks, = optimize_ticks(smin, smax; scale)
    return (n < 1 ? empty(ticks) : [argmin(t -> abs(t - (smin + smax) / 2), ticks)]), smin, smax
end

# at most `n` multiples of 1, 2 or 5 times a power of 10 within `smin, smax`
function round_step_ticks(smin, smax, n, scale)
    raw = (smax - smin) / (n - 1)
    # whole powers of the base on a log axis, if there are two of them
    if scale ∈ _log_scales && smax - smin ≥ 2
        raw = max(raw, 1)
    end
    if !(isfinite(raw) && raw > 0)
        return [smin, smax]
    end
    magnitude = exp10(floor(log10(raw)))
    step = magnitude * first(m for m in (1, 2, 5, 10) if m * magnitude ≥ raw)
    multiples = ceil(smin / step - 1.0e-6):floor(smax / step + 1.0e-6)
    return round.(multiples .* step; digits = max(0, -floor(Int, log10(step))))
end

# splits `ticks = (steady = true, ...)` into the ticks without `steady`, `:auto` if nothing else is given, and its value
function split_steady(ticks::NamedTuple)
    steady = get(ticks, :steady, false)
    steady isa Bool || throw(ArgumentError("`ticks = $ticks`: give `steady` as `true` or `false`"))
    counts = Base.structdiff(ticks, NamedTuple{(:steady,)})
    return isempty(counts) && !isempty(ticks) ? :auto : counts, steady
end

# the `(min, ideal, max)` numbers of ticks of `ticks = (min = ..., max = ..., ideal = ...)` or `ticks = (exact = ...,)`
function tick_counts(ticks::NamedTuple, scale)
    fail(why) = throw(ArgumentError("`ticks = $ticks`: $why"))
    !isempty(ticks) && keys(ticks) ⊆ (:min, :max, :ideal, :exact) && all(v -> v isa Integer && v ≥ 0, ticks) ||
        fail("give `min`, `max`, `ideal` or `exact` as nonnegative integers")
    if haskey(ticks, :exact)
        length(ticks) == 1 || fail("`exact` cannot be combined with `min`, `max` or `ideal`")
        n = Int(ticks.exact)
        return n, n, n
    end
    lo, ideal, hi = map(k -> haskey(ticks, k) ? Int(ticks[k]) : nothing, (:min, :ideal, :max))
    issorted(filter(!isnothing, [lo, ideal, hi])) || fail("`min ≤ ideal ≤ max` is required")
    lo = something(lo, min(scale ∈ _log_scales ? 2 : 4, cld(something(hi, 8), 2), something(ideal, 8)))
    hi = something(hi, max(8, 2lo, something(ideal, 0) + 3))
    return lo, something(ideal, clamp(5, lo, hi)), hi
end

# round ticks within `smin, smax` if a number of them in `lo:hi` fits, else `ideal` evenly spaced ones
function optimize_counted_ticks(smin, smax, lo, ideal, hi; scale = :identity, steady_step = false)
    # a log axis with a limit at 0 has no span to place ticks in
    isfinite(smin) && isfinite(smax) || return ideal == 0 ? Float64[] : [smin, smax]
    ideal < 2 && return first(optimize_int_ticks(smin, smax, ideal; scale))
    if ideal > MAX_OPTIMIZED_TICKS
        return collect(range(smin, smax, ideal))
    end
    lo, hi = max(lo, 2), min(hi, 2MAX_OPTIMIZED_TICKS)
    # without such ticks, `optimize_ticks` warns and returns others
    ticks, = with_logger(NullLogger()) do
        optimize_ticks(smin, smax; k_min = lo, k_max = hi, k_ideal = ideal, scale, steady_step)
    end
    fits = lo ≤ length(ticks) ≤ hi && all(t -> smin ≤ t ≤ smax, ticks)
    return fits ? ticks : collect(range(smin, smax, ideal))
end

ticks_type(ticks::AVec{<:Real}) = :ticks  # COV_EXCL_LINE
ticks_type(ticks::AVec{<:AbstractString}) = :labels  # COV_EXCL_LINE
ticks_type(ticks::Tuple{<:Union{AVec, Tuple}, <:Union{AVec, Tuple}}) = :ticks_and_labels  # COV_EXCL_LINE
ticks_type(ticks) = :invalid  # COV_EXCL_LINE

# get_ticks from axis symbol :x, :y, or :z

Commons.get_ticks(ticks::NTuple{2, Any}, args...) = ticks
Commons.get_ticks(::Nothing, cvals::T, args...) where {T} = T[], String[]
Commons.get_ticks(ticks::Bool, args...) =
    ticks ? get_ticks(:auto, args...) : get_ticks(nothing, args...)
Commons.get_ticks(::T, args...) where {T} =
    throw(ArgumentError("Unknown ticks type in get_ticks: $T"))

# do not specify array item type to also catch e.g. "xlabel=[]" and "xlabel=([],[])"
_has_ticks(v::AVec) = !isempty(v)
_has_ticks(t::Tuple{AVec, AVec}) = !isempty(t[1])
_has_ticks(s::Symbol) = s ≢ :none
_has_ticks(b::Bool) = b
_has_ticks(t::NamedTuple) = !any(k -> get(t, k, 1) == 0, (:max, :ideal, :exact))
_has_ticks(::Nothing) = false  # COV_EXCL_LINE
_has_ticks(::Any) = true  # COV_EXCL_LINE

_transform_ticks(ticks, axis) = ticks
_transform_ticks(ticks::AbstractArray{T}, axis) where {T <: Dates.TimeType} =
    Dates.value.(ticks)
function _transform_ticks(ticks::NTuple{2, Any}, axis)
    t = _transform_ticks(ticks[1], axis)
    return (t isa Tuple ? first(t) : t, ticks[2])
end

function num_minor_intervals(axis, step = nothing)
    n_ticks = axis[:minorticks]
    return if !(n_ticks isa Bool) && n_ticks isa Integer && n_ticks ≥ 0
        n_ticks + 1  # `n` minor ticks cut a major interval into `n + 1` pieces
    else   # `:auto` or `true`
        if (base = get(_log_scale_bases, axis[:scale], nothing)) == 10
            Int(base - 1)
        elseif axis[:scale] ≡ :identity && step isa Real
            _nice_minor_intervals(step)
        else
            DEFAULT_MINOR_TICKS[] + 1
        end
    end::Int
end

# the count closest to the default which cuts `step` into minor steps of 1 or 5 times a power of 10
function _nice_minor_intervals(step)
    n = DEFAULT_MINOR_TICKS[] + 1
    (isfinite(step) && step > 0) || return n
    nice = filter(2:10) do k
        m = step / k
        any(≈(m / exp10(floor(log10(m)))), (1, 5, 10))
    end
    return isempty(nice) ? n : argmin(k -> abs(k - n), nice)
end

no_minor_intervals(axis) =
if (n_ticks = axis[:minorticks]) ≡ false
    true  # must be tested with `===` since Bool <: Integer
elseif n_ticks ∈ (:none, nothing)
    true
elseif (n_ticks ≡ :auto && !axis[:minorgrid])
    true
else
    false
end

function get_minor_ticks(sp, axis, ticks_and_labels)
    no_minor_intervals(axis) && return
    ticks = first(ticks_and_labels)
    length(ticks) < 2 && return

    amin, amax = axis_limits(sp, axis[:letter])
    scale = axis[:scale]
    base = get(_log_scale_bases, scale, nothing)

    # add one phantom tick either side of the ticks to ensure minor ticks extend to the axis limits
    if (log_scaled = scale ∈ _log_scales)
        sub = round(Int, log(base, ticks[2] / ticks[1]))
        ticks = [ticks[1] * (ticks[1] / ticks[2]); ticks; ticks[end] * (ticks[end] / ticks[end - 1])]
    else
        sub = 1  # unused
        ratio = length(ticks) > 2 ? (ticks[3] - ticks[2]) / (ticks[2] - ticks[1]) : 1
        first_step = ticks[2] - ticks[1]
        last_step = ticks[end] - ticks[end - 1]
        ticks = [ticks[1] - first_step / ratio; ticks; ticks[end] + last_step * ratio]
    end

    n_minor_intervals = num_minor_intervals(axis)
    minorticks = sizehint!(eltype(ticks)[], n_minor_intervals * sub * length(ticks))
    for i in 2:length(ticks)
        lo = ticks[i - 1]
        hi = ticks[i]
        (isfinite(lo) && isfinite(hi) && hi > lo) || continue
        decades = log_scaled ? round(Int, log(base, hi / lo)) : 0
        if decades > 0
            # a pair can span several decades, not all pairs the same, so the count has
            # to be taken per pair rather than once for the whole axis
            for e in 1:decades
                lo_ = lo * base^(e - 1)
                hi_ = lo_ * base
                step = (hi_ - lo_) / n_minor_intervals
                # a decade boundary inside the pair is itself a minor tick, the ones
                # bounding the pair are major ticks
                e > 1 && push!(minorticks, lo_)
                append!(minorticks, collect((lo_ + step):step:(hi_ - step / 2)))
            end
        else
            step = (hi - lo) / num_minor_intervals(axis, hi - lo)
            append!(minorticks, collect((lo + step):step:(hi - step / 2)))
        end
    end
    return minorticks[amin .≤ minorticks .≤ amax]
end

end
