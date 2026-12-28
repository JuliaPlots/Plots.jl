const _label_func =
    Dict{Symbol, Function}(:log10 => x -> "10^$x", :log2 => x -> "2^$x", :ln => x -> "e^$x")
labelfunc(scale::Symbol, ::AbstractBackend) = get(_label_func, scale, string)

const _label_func_tex = Dict{Symbol, Function}(
    :log10 => x -> "10^{$x}",
    :log2 => x -> "2^{$x}",
    :ln => x -> "e^{$x}",
)
labelfunc_tex(scale::Symbol) = get(_label_func_tex, scale, convert_sci_unicode)

# a user provided function is called with the values as they were given, e.g. `Date`s,
# while the ticks are placed as the formatter of their type would
struct TypedFormatter{F <: Function} <: Function
    formatter::F
    type::Formatted
end
(f::TypedFormatter)(x) = f.formatter(f.type.inverse(x))

typed_formatter(formatter::Function, type::Formatted) =
    formatter ≡ type.formatter ? formatter : TypedFormatter(formatter, type)
typed_formatter(formatter, type) = formatter

"""
    formatter_ticks(formatter, amin, amax)

The ticks and labels between `amin` and `amax` on a linear axis whose values come from a type with the `formatter`
of its type recipe, or `nothing` to place them as for numbers. A package defines a method for the formatter of its
type to start the ticks at round values of it, as `Date`s get whole days, months or years.
"""
formatter_ticks(formatter, amin, amax) = nothing
# `optimize_datetime_ticks` takes the values of `DateTime`s, which are 864e5 times those of `Date`s
function formatter_ticks(::typeof(RecipesPipeline.dateformatter), amin, amax)
    ticks, labels = optimize_datetime_ticks(864.0e5 * amin, 864.0e5 * amax; k_min = 2, k_max = 4)
    return ticks / 864.0e5, labels
end
formatter_ticks(::typeof(RecipesPipeline.datetimeformatter), amin, amax) =
    optimize_datetime_ticks(amin, amax; k_min = 2, k_max = 4)

# calendar ticks with a number of them in `lo:hi`, the closest to `ideal`, or `nothing`
function counted_date_ticks(formatter, amin, amax, (lo, ideal, hi))
    ms = formatter ≡ RecipesPipeline.dateformatter ? 864.0e5 : 1.0
    best = nothing
    for k_min in unique((2, max(lo, 2))), k_max in 1:hi
        ticks, labels = optimize_datetime_ticks(ms * amin, ms * amax; k_min, k_max)
        lo ≤ length(ticks) ≤ hi || continue
        if best ≡ nothing || abs(length(ticks) - ideal) < abs(length(first(best)) - ideal)
            best = ticks / ms, labels
        end
    end
    return best
end

function optimal_ticks_and_labels(ticks, alims, scale, formatter, widen = false; steady_step = false)
    amin, amax = alims
    typeformatter = formatter isa TypedFormatter ? formatter.type.formatter : formatter

    # scale the limits
    sf, invsf, noop = scale_inverse_scale_func(scale)

    counts = ticks isa NamedTuple ? Ticks.tick_counts(ticks, scale) : nothing
    calendar = counts ≢ nothing && counts[2] > 1 &&
        typeformatter in (RecipesPipeline.dateformatter, RecipesPipeline.datetimeformatter)

    tl = if !noop
        nothing
    elseif ticks ≡ nothing
        formatter_ticks(typeformatter, amin, amax)
    elseif calendar
        counted_date_ticks(typeformatter, amin, amax, counts)
    end
    if tl ≢ nothing
        ticks, labels = tl
        return ticks, formatter isa TypedFormatter ? get_labels(formatter, ticks, scale) : labels
    end

    # a colorbar of data that is all NaN has no limits to put ticks in
    isfinite(amin) && isfinite(amax) || return Float64[], String[]

    # get a list of well-laid-out ticks
    scaled_ticks = if ticks ≡ nothing || counts ≢ nothing
        # `:offset` places round ticks on what it leaves of the limits
        shift = formatter ≡ :offset && noop ? first(tick_offset((amin, amax))) : 0.0
        lo, hi = sf(amin) - shift, sf(amax) - shift
        # `optimize_ticks` finds no ticks for limits below about 1e-15 (#3830)
        a = max(abs(lo), abs(hi))
        m = 0 < a < 1.0e-10 ? exp10(floor(log10(a))) : 1.0
        t = if counts ≡ nothing
            Ticks.optimize_ticks(
                lo / m,
                hi / m;
                k_min = scale ∈ _log_scales ? 2 : 4, # minimum number of ticks
                k_max = 8, # maximum number of ticks
                scale,
                steady_step,
            ) |> first
        else
            Ticks.optimize_counted_ticks(lo / m, hi / m, counts...; scale, steady_step)
        end
        iszero(shift) ? t .* m : unique(t .* m .+ shift)
    elseif typeof(ticks) <: Int
        # NOTE: with `widen`, `axis_limits` expands the limits to the span returned here
        optimize_int_ticks(sf(amin), sf(amax), ticks; scale, widen) |> first
    else
        map(sf, filter(t -> amin ≤ t ≤ amax, ticks))
    end
    unscaled_ticks = noop ? scaled_ticks : map(invsf, scaled_ticks)
    label_ticks = scaled_ticks
    if counts ≢ nothing
        # an end tick is not to fall outside the limits by rounding
        unscaled_ticks = clamp.(unscaled_ticks, amin, amax)
        # evenly spaced ticks would be labelled with all their digits
        if length(scaled_ticks) > 1 && 0 < (step = scaled_ticks[2] - scaled_ticks[1]) < Inf
            # whole days once ticks are far enough apart for the difference not to show
            days = typeformatter ≡ RecipesPipeline.dateformatter && step ≥ 10
            label_ticks = round.(scaled_ticks; digits = days ? 0 : max(0, 2 - floor(Int, log10(step))))
        end
    end

    labels::Vector{String} = if any(isfinite, unscaled_ticks)
        get_labels(formatter, label_ticks, scale)
    else
        String[]  # no finite ticks to show...
    end

    return unscaled_ticks, labels
end

# a formatter given as a function labels the discrete values too
discrete_labels(dvals, formatter::Function) = map(string ∘ formatter, dvals)
discrete_labels(dvals, formatter) = formatter ≡ :none ? fill("", length(dvals)) : string.(dvals)

Commons.get_ticks(ticks::Symbol, cvals::T, dvals, alims, scale, formatter) where {T} =
if ticks ≡ :none
    T[], String[]
elseif !isempty(dvals)
    n = length(dvals)
    if ticks ≡ :all || n < 16
        cvals, discrete_labels(dvals, formatter)
    else
        Δ = ceil(Int, n / 10)
        rng = Δ:Δ:n
        cvals[rng], discrete_labels(dvals[rng], formatter)
    end
else
    optimal_ticks_and_labels(nothing, alims, scale, formatter)
end

Commons.get_ticks(ticks::AVec, cvals, dvals, args...) =
    optimal_ticks_and_labels(ticks, args...)
function Commons.get_ticks(ticks::NamedTuple, cvals, dvals, alims, scale, formatter)
    counts, steady_step = Ticks.split_steady(ticks)
    if isempty(dvals)
        counts = counts ≡ :auto ? nothing : counts
        return optimal_ticks_and_labels(counts, alims, scale, formatter; steady_step)
    end
    counts ≡ :auto && return Commons.get_ticks(:auto, cvals, dvals, alims, scale, formatter)
    lo, ideal, hi = Ticks.tick_counts(counts, scale)
    n = haskey(counts, :ideal) || haskey(counts, :exact) ? ideal : clamp(length(dvals), lo, hi)
    return Commons.get_ticks(min(n, length(dvals)), cvals, dvals, alims, scale, formatter)
end
Commons.get_ticks(ticks::Int, cvals, dvals, alims, scale, formatter, widen = false) =
if isempty(dvals)
    optimal_ticks_and_labels(ticks, alims, scale, formatter, widen)
else
    n = length(dvals)
    rng = if ticks > 1
        round.(Int, range(1, stop = n, length = ticks))
    else  # the middle category, or none
        ticks == 1 ? [cld(n, 2)] : Int[]
    end
    cvals[rng], discrete_labels(dvals[rng], formatter)
end

# the ticks of the angle axis of a polar plot: angles in radians labelled in degrees, a count of them dividing the turn
function polar_angle_ticks(ticks, formatter)
    ticks = ticks isa NamedTuple ? first(Ticks.split_steady(ticks)) : ticks
    vals, labs = if ticks isa Tuple
        ticks
    else
        vals = if ticks isa AVec
            ticks
        elseif ticks isa NamedTuple || (ticks isa Integer && !(ticks isa Bool))
            n = ticks isa Integer ? Int(ticks) : Ticks.tick_counts(ticks, :identity)[2]
            (0:(n - 1)) .* (2π / n)
        else
            (0:7) .* (π / 4)
        end
        labs = if formatter isa Function
            get_labels(formatter, vals, :identity)
        elseif formatter ≡ :none
            fill("", length(vals))
        else
            map(v -> replace(string(round(rad2deg(v); digits = 2) + 0.0), r"\.0$" => "") * "°", vals)
        end
        collect(vals), labs
    end
    # a full turn lands on the first tick again
    keep = unique(i -> round.(Int, 1.0e6 .* sincos(vals[i])), eachindex(vals))
    return vals[keep], [_cycle(labs, i) for i in keep]
end

# the backend whose labels the ticks get, that of their plot rather than the current one
const TICK_LABEL_BACKEND = ScopedValue{Union{Nothing, AbstractBackend}}(nothing)

get_labels(formatter::Symbol, scaled_ticks, scale) =
if formatter in (:auto, :plain, :scientific, :engineering)
    # a log axis writes the exponents as the power of its base, which is scientific already
    style = scale ∈ _log_scales && formatter ≢ :plain ? :auto : formatter
    map(labelfunc(scale, something(TICK_LABEL_BACKEND[], backend())), Showoff.showoff(scaled_ticks, style))
elseif formatter ≡ :si
    map(si_label ∘ scale_inverse_scale_func(scale)[2], scaled_ticks)
elseif formatter ≡ :latex
    map(
        l -> string("\$", replace(l, '×' => "\\times"), "\$"),
        map(labelfunc_tex(scale), Showoff.showoff(scaled_ticks, :auto)),
    )
elseif formatter ≡ :offset
    scale ∈ _log_scales && return get_labels(:auto, scaled_ticks, scale)
    offset, exponent = tick_offset(scaled_ticks)
    values = (scaled_ticks .- offset) ./ exp10(exponent)
    # drop the digits which are only rounding noise of the ticks
    noise = 4 * Base.eps(float(maximum(abs, scaled_ticks; init = 0.0))) / exp10(exponent)
    digits = noise > 0 ? clamp(floor(Int, -log10(noise)), 1, 12) : 12
    get_labels(:plain, round.(values; digits), scale)
elseif formatter ≡ :none
    fill("", length(scaled_ticks))  # empty labels, a backend labels the ticks given none
else
    throw(ArgumentError("Unknown formatter `:$formatter`, choose from `:auto`, `:plain`, `:scientific`, `:engineering`, `:si`, `:offset`, `:latex` and `:none`, or give a function"))
end

# the offset and the power of ten which `formatter = :offset` takes out of the tick labels
function tick_offset(ticks)
    vals = filter(isfinite, ticks)
    isempty(vals) && return 0.0, 0
    lo, hi = extrema(vals)
    offset = 0.0
    if lo < hi && (lo > 0 || hi < 0)
        m = exp10(ceil(Int, log10(hi - lo)))
        common = trunc((lo > 0 ? lo : hi) / m)
        # only worth it when it saves digits
        abs(common) ≥ 1000 && (offset = round(common * m; sigdigits = 15))
    end
    largest = maximum(v -> abs(v - offset), vals)
    exponent = largest > 0 ? floor(Int, log10(largest)) : 0
    return offset, abs(exponent) < 4 ? 0 : exponent
end

# what was taken out of the tick labels, as `×1e-8 +10`, to be written with the guide
function tick_offset_note(sp, axis)
    (axis[:scale] ∈ _log_scales || !isempty(axis[:discrete_values]) || axis[:ticks] isa Tuple) && return ""
    offset, exponent = tick_offset(first(get_ticks(sp, axis)))
    number(x) = replace(string(x), r"\.0(?=$|e)" => "")
    factor = exponent == 0 ? "" : "×1e$exponent"
    shift = iszero(offset) ? "" : (offset > 0 ? "+" : "") * number(offset)
    return join(filter(!isempty, [factor, shift]), " ")
end

const _si_prefixes = ("y", "z", "a", "f", "p", "n", "µ", "m", "", "k", "M", "G", "T", "P", "E", "Z", "Y")

# a value with the SI prefix of its thousands, as `500µ` or `1.5k`
function si_label(v)
    v = round(v; sigdigits = 8)
    (iszero(v) || !isfinite(v)) && return only(Showoff.showoff([v], :plain))
    k = clamp(floor(Int, log10(abs(v)) / 3), -8, 8)
    return only(Showoff.showoff([round(v / exp10(3k); sigdigits = 12)], :plain)) * _si_prefixes[k + 9]
end

function get_labels(formatter::Function, scaled_ticks, scale)
    sf, invsf, _ = scale_inverse_scale_func(scale)
    fticks = map(formatter ∘ invsf, scaled_ticks)
    # extrema can extend outside the region where Categorical tick values are defined
    #   CategoricalArrays's recipe gives "missing" label to those
    filter!(!ismissing, fticks)
    eltype(fticks) <: Number && return get_labels(:auto, map(sf, fticks), scale)
    return fticks
end

# Ticks getter functions
for l in (:x, :y, :z)
    axis = string(l, "-axis")  # "x-axis"
    ticks = string(l, "ticks") # "xticks"
    f = Symbol(ticks)          # :xticks
    @eval begin
        """
            $($f)(p::Plot)

        returns a vector of the $($axis) ticks of the subplots of `p`.

        Example use:

        ```jldoctest
        julia> p = plot(1:5, $($ticks)=[1,2])

        julia> $($f)(p)
        1-element Vector{Tuple{Vector{Float64}, Vector{String}}}:
         ([1.0, 2.0], ["1", "2"])
        ```

        If `p` consists of a single subplot, you might want to grab
        only the first element, via

        ```jldoctest
        julia> $($f)(p)[1]
        ([1.0, 2.0], ["1", "2"])
        ```

        or you can call $($f) on the first (only) subplot of `p` via

        ```jldoctest
        julia> $($f)(p[1])
        ([1.0, 2.0], ["1", "2"])
        ```
        """
        $f(p::Plot) = get_ticks(p, $(Meta.quot(l)))
        """
            $($f)(sp::Subplot)

        returns the $($axis) ticks of the subplot `sp`.

        Note that the ticks are returned as tuples of values and labels:

        ```jldoctest
        julia> sp = plot(1:5, $($ticks)=[1,2]).subplots[1]
        Subplot{1}

        julia> $($f)(sp)
        ([1.0, 2.0], ["1", "2"])
        ```
        """
        $f(sp::Subplot) = get_ticks(sp, $(Meta.quot(l)))
        export $f
    end
end

# -------------------------------------------------------------------------

# using the axis extrema and limit overrides, return the min/max value for this axis

# -------------------------------------------------------------------------

# these methods track the discrete (categorical) values which correspond to axis continuous values (cv)
# whenever we have discrete values, we automatically set the ticks to match.
# we return (continuous_value, discrete_index)
discrete_value!(plotattributes, letter::Symbol, dv) =
let l = if plotattributes[:permute] ≢ :none
        filter(!=(letter), plotattributes[:permute]) |> only
    else
        letter
    end
    discrete_value!(plotattributes[:subplot][get_attr_symbol(l, :axis)], dv)
end

discrete_value!(axis::Axis, dv) =
if (cv_idx = get(axis[:discrete_map], dv, -1)) == -1
    # not from the extrema once there are categories, as bars reach beyond the last one
    cvs = axis[:continuous_values]
    cv = isempty(cvs) ? NaNMath.max(0.5, axis[:extrema].emax + 1) : last(cvs) + 1  # each one is past the previous
    expand_extrema!(axis, cv)
    push!(axis[:discrete_values], dv)
    push!(axis[:continuous_values], cv)
    cv_idx = length(axis[:discrete_values])
    axis[:discrete_map][dv] = cv_idx
    cv, cv_idx
else
    cv = axis[:continuous_values][cv_idx]
    cv, cv_idx
end

# continuous value... just pass back with axis negative index
discrete_value!(axis::Axis, cv::Number) = (cv, -1)

# add the discrete value for each item.  return the continuous values and the indices
function discrete_value!(axis::Axis, v::AVec)
    cvec = zeros(axes(v))
    discrete_indices = similar(Array{Int}, axes(v))
    _discrete_values!(cvec, discrete_indices, axis, axis[:discrete_map], axis[:continuous_values], v)
    return cvec, discrete_indices
end

# Function barrier: looks up the categories already on the axis without reading the untyped attributes for each value
function _discrete_values!(cvec, discrete_indices, axis, dmap, cvals, v)
    for i in eachindex(v)
        dv = v[i]
        idx = dv isa Number ? -1 : get(dmap, dv, -1)::Int
        if idx == -1
            cvec[i], discrete_indices[i] = discrete_value!(axis, dv)
        else
            cvec[i], discrete_indices[i] = cvals[idx], idx
        end
    end
    return nothing
end

# add the discrete value for each item.  return the continuous values and the indices
function discrete_value!(axis::Axis, v::AMat)
    cmat = zeros(axes(v))
    discrete_indices = similar(Array{Int}, axes(v))
    for I in eachindex(v)
        cmat[I], discrete_indices[I] = discrete_value!(axis, v[I])
    end
    return cmat, discrete_indices
end

discrete_value!(axis::Axis, v::Surface) = map(Surface, discrete_value!(axis, v.surf))

# -------------------------------------------------------------------------

const grid_factor_2d = Ref(1.2)
const grid_factor_3d = Ref(grid_factor_2d[] / 100)

function add_major_or_minor_segments_2d(
        sp,
        ax,
        oax,
        oas,
        oamM,
        ticks,
        grid,
        tick_segments,
        segments,
        factor,
        cond,
    )
    ticks ≡ nothing && return
    if cond
        f, invf = scale_inverse_scale_func(oax[:scale])
        tick_start, tick_stop = if sp[:framestyle] ≡ :origin
            oamin, oamax = oamM
            t = factor * (f(oamax) - f(oamin))
            (invf(f(first(oas)) - t), invf(f(first(oas)) + t))
        else
            ticks_in = ax[:tick_direction] ≡ :out ? -1 : 1
            oa1, oa2 = oas
            t = invf(f(oa1) + factor * (f(oa2) - f(oa1)) * ticks_in)
            (oa1, t)
        end
    end
    isy = ax[:letter] ≡ :y
    for tick in ticks
        (ax[:showaxis] && cond) && push!(
            tick_segments,
            reverse_if((tick, tick_start), isy),
            reverse_if((tick, tick_stop), isy),
        )
        grid && push!(
            segments,
            reverse_if((tick, first(oamM)), isy),
            reverse_if((tick, last(oamM)), isy),
        )
    end
    return
end

# compute the line segments which should be drawn for this axis
function axis_drawing_info(sp, letter)
    # get axis objects, ticks and minor ticks
    letters = axes_letters(sp, letter)
    ax, oax = map(l -> sp[get_attr_symbol(l, :axis)], letters)
    (amin, amax), oamM = map(l -> axis_limits(sp, l), letters)

    ticks = get_ticks(sp, ax, update = false)
    minor_ticks = get_minor_ticks(sp, ax, ticks)

    # initialize the segments
    segments, tick_segments, grid_segments, minorgrid_segments, border_segments =
        map(_ -> Segments(2), 1:5)

    if sp[:framestyle] ≢ :none
        isy = letter ≡ :y
        oa1, oa2 = oas = if sp[:framestyle] ≡ :origin
            # at the nearest edge when the origin is outside the limits
            o = clamp(0, oamM...)
            o, o
        elseif sp[:framestyle] ≡ :zerolines
            0, 0
        else
            xor(ax[:mirror], oax[:flip]) ? reverse(oamM) : oamM
        end
        if ax[:showaxis]
            if sp[:framestyle] ≢ :grid
                push!(segments, reverse_if((amin, oa1), isy), reverse_if((amax, oa1), isy))
                # don't show the 0 tick label for the origin framestyle
                if (
                        sp[:framestyle] ≡ :origin &&
                            ticks ∉ (:none, nothing, false) &&
                            length(ticks) > 1
                    )
                    if (i = findfirst(==(0), ticks[1])) ≢ nothing
                        deleteat!(ticks[1], i)
                        deleteat!(ticks[2], i)
                    end
                end
            end
            # top spine
            sp[:framestyle] in (:semi, :box) && push!(
                border_segments,
                reverse_if((amin, oa2), isy),
                reverse_if((amax, oa2), isy),
            )
        end
        if ax[:ticks] ∉ (:none, nothing, false)
            ax_length = letter ≡ :x ? height(sp.plotarea).value : width(sp.plotarea).value

            # add major grid segments
            add_major_or_minor_segments_2d(
                sp,
                ax,
                oax,
                oas,
                oamM,
                first(ticks),
                ax[:grid],
                tick_segments,
                grid_segments,
                grid_factor_2d[] / ax_length,
                ax[:tick_direction] ≢ :none,
            )
            if sp[:framestyle] ≡ :box && !twin_on_other_side(sp, letter)
                add_major_or_minor_segments_2d(
                    sp,
                    ax,
                    oax,
                    reverse(oas),
                    oamM,
                    first(ticks),
                    ax[:grid],
                    tick_segments,
                    grid_segments,
                    grid_factor_2d[] / ax_length,
                    ax[:tick_direction] ≢ :none,
                )
            end

            # add minor grid segments
            if ax[:minorticks] ∉ (:none, nothing, false) || ax[:minorgrid]
                add_major_or_minor_segments_2d(
                    sp,
                    ax,
                    oax,
                    oas,
                    oamM,
                    minor_ticks,
                    ax[:minorgrid],
                    tick_segments,
                    minorgrid_segments,
                    grid_factor_2d[] / 2ax_length,
                    true,
                )
                if sp[:framestyle] ≡ :box && !twin_on_other_side(sp, letter)
                    add_major_or_minor_segments_2d(
                        sp,
                        ax,
                        oax,
                        reverse(oas),
                        oamM,
                        minor_ticks,
                        ax[:minorgrid],
                        tick_segments,
                        minorgrid_segments,
                        grid_factor_2d[] / 2ax_length,
                        true,
                    )
                end
            end
        end
    end

    return (
        ticks = ticks,
        segments = segments,
        tick_segments = tick_segments,
        grid_segments = grid_segments,
        minorgrid_segments = minorgrid_segments,
        border_segments = border_segments,
    )
end

# whether the viewer is on the xmax side and on the ymax side
function viewer_sides_3d(sp)
    azimuth = sp[:camera][1]
    return sind(azimuth) ≥ 0, cosd(azimuth) < 0
end

# whether the (near, far) coordinates of an axis, or of its grid walls, are opposite to the default camera ones
function axis_swap_3d(sp, letter; grid = false)
    xmax_side, ymax_side = viewer_sides_3d(sp)
    return if letter ≡ :x
        (ymax_side, false)
    elseif letter ≡ :y
        (!xmax_side, false)
    else
        (grid ? ymax_side : !xmax_side, grid ? !xmax_side : ymax_side)
    end
end

function add_major_or_minor_segments_3d(
        sp,
        ax,
        nax,
        nas,
        fas,
        namM,
        ticks,
        grid,
        tick_segments,
        segments,
        factor,
        cond,
    )
    ticks ≡ nothing && return
    if cond
        f, invf = scale_inverse_scale_func(nax[:scale])
        tick_start, tick_stop = if sp[:framestyle] ≡ :origin
            namin, namax = namM
            t = invf(f(0) + factor * (f(namax) - f(namin)))
            (-t, t)
        else
            na0, na1 = nas
            ticks_in = ax[:tick_direction] ≡ :out ? -1 : 1
            t = invf(f(na0) + factor * (f(na1) - f(na0)) * ticks_in)
            (na0, t)
        end
    end
    letter = ax[:letter]
    if grid
        sn, sf = axis_swap_3d(sp, letter)
        gn, gf = axis_swap_3d(sp, letter, grid = true)
        fa0_, fa1_ = reverse_if(fas, ax[:mirror] ⊻ sf ⊻ gf)
        ga0_, ga1_ = if sp[:framestyle] in (:origin, :zerolines)
            reverse_if(namM, ax[:mirror] ⊻ gn)
        else
            reverse_if(nas, ax[:mirror] ⊻ sn ⊻ gn)
        end
    end
    for tick in ticks
        (ax[:showaxis] && cond) && push!(
            tick_segments,
            sort_3d_axes(tick, tick_start, first(fas), letter),
            sort_3d_axes(tick, tick_stop, first(fas), letter),
        )
        grid && push!(
            segments,
            sort_3d_axes(tick, ga0_, fa0_, letter),
            sort_3d_axes(tick, ga1_, fa0_, letter),
            sort_3d_axes(tick, ga1_, fa0_, letter),
            sort_3d_axes(tick, ga1_, fa1_, letter),
        )
    end
    return
end

function axis_drawing_info_3d(sp, letter)
    letters = axes_letters(sp, letter)
    ax, nax, fax = map(l -> sp[get_attr_symbol(l, :axis)], letters)
    (amin, amax), namM, famM = map(l -> axis_limits(sp, l), letters)

    ticks = get_ticks(sp, ax, update = false)
    minor_ticks = get_minor_ticks(sp, ax, ticks)

    # initialize the segments
    segments, tick_segments, grid_segments, minorgrid_segments, border_segments =
        map(_ -> Segments(3), 1:5)

    if sp[:framestyle] ≢ :none  # && letter ≡ :x
        sn, sf = axis_swap_3d(sp, letter)
        na0, na1 =
            nas = if sp[:framestyle] in (:origin, :zerolines)
            0, 0
        else
            reverse_if(reverse_if(namM, letter ≡ :y), xor(ax[:mirror], nax[:flip], sn))
        end
        fa0, fa1 = fas = if sp[:framestyle] in (:origin, :zerolines)
            0, 0
        else
            reverse_if(famM, xor(ax[:mirror], fax[:flip], sf))
        end
        if ax[:showaxis]
            if sp[:framestyle] ≢ :grid
                push!(
                    segments,
                    sort_3d_axes(amin, na0, fa0, letter),
                    sort_3d_axes(amax, na0, fa0, letter),
                )
                # don't show the 0 tick label for the origin framestyle
                if (
                        sp[:framestyle] ≡ :origin &&
                            ticks ∉ (:none, nothing, false) &&
                            length(ticks) > 1
                    )
                    if (i = findfirst(==(0), ticks[1])) ≢ nothing
                        deleteat!(ticks[1], i)
                        deleteat!(ticks[2], i)
                    end
                end
            end
            sp[:framestyle] in (:semi, :box) && push!(
                border_segments,
                sort_3d_axes(amin, na1, fa1, letter),
                sort_3d_axes(amax, na1, fa1, letter),
            )
        end

        if ax[:ticks] ∉ (:none, nothing, false)
            # add major grid segments
            add_major_or_minor_segments_3d(
                sp,
                ax,
                nax,
                nas,
                fas,
                namM,
                first(ticks),
                ax[:grid],
                tick_segments,
                grid_segments,
                grid_factor_3d[],
                ax[:tick_direction] ≢ :none,
            )

            # add minor grid segments
            if ax[:minorticks] ∉ (:none, nothing, false) || ax[:minorgrid]
                add_major_or_minor_segments_3d(
                    sp,
                    ax,
                    nax,
                    nas,
                    fas,
                    namM,
                    minor_ticks,
                    ax[:minorgrid],
                    tick_segments,
                    minorgrid_segments,
                    grid_factor_3d[] / 2,
                    true,
                )
            end
        end
    end

    return (
        ticks = ticks,
        segments = segments,
        tick_segments = tick_segments,
        grid_segments = grid_segments,
        minorgrid_segments = minorgrid_segments,
        border_segments = border_segments,
    )
end

# a formula with `\\` row breaks, as `L"a \\ b"`, as one formula per line, for the backends that draw a line
# break but not a formula row break
function tex_rows(s::AbstractString)
    (startswith(s, '$') && endswith(s, '$') && length(s) > 2 && occursin("\\\\", s)) || return s
    body = replace(chop(s; head = 1, tail = 1), r"\\(?:begin|end)\{(?:split|aligned|gathered)\}" => "")
    # matrices and the like need their rows, and `$a$ \\ $b$` is not one formula
    occursin(r"\\begin|(?<!\\)\$", body) && return s
    # `&` only aligns the rows
    rows = (replace(strip(row), r"(?<!\\)&" => "", r"\s+" => " ") for row in split(body, "\\\\"))
    return join(("\$" * row * "\$" for row in rows if !isempty(row)), '\n')
end
tex_rows(x) = x
