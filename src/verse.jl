# Verse: Core Type from Gay.jl MultiverseGeometric
# ================================================
#
# A verse is a parallel universe in the Hamkins multiverse.
# Each verse has a deterministic chromatic identity.

module VerseCore

export Verse, root_verse, partition, pushdown!, pullup!, resolve!
export verse_fingerprint, verse_color, fingerprint_compatibility

using Random

# ═══════════════════════════════════════════════════════════════════════════════
# SPI Core (Simplified from Gay.jl)
# ═══════════════════════════════════════════════════════════════════════════════

const GAY_SEED = 0x9e3779b97f4a7c15

function splitmix64(x::UInt64)
    z = x + 0x9e3779b97f4a7c15
    z = (z ⊻ (z >> 30)) * 0xbf58476d1ce4e5b9
    z = (z ⊻ (z >> 27)) * 0x94d049bb133111eb
    z ⊻ (z >> 31)
end

function hash_color(seed::UInt64, fp::UInt64)
    h = splitmix64(seed ⊻ fp)
    r = Float32((h >> 0) & 0xFFFF) / 65535.0f0
    g = Float32((h >> 16) & 0xFFFF) / 65535.0f0
    b = Float32((h >> 32) & 0xFFFF) / 65535.0f0
    (r, g, b)
end

# ═══════════════════════════════════════════════════════════════════════════════
# Verse Type
# ═══════════════════════════════════════════════════════════════════════════════

"""
    Verse

A parallel universe in the Hamkins multiverse.

Fields:
- `id`: Unique identifier (fingerprint-derived)
- `name`: Human-readable name
- `parent`: Parent verse (or nothing for root)
- `children`: Child verses (partition)
- `fingerprint`: XOR-combinable chromatic identity
- `color`: Deterministic RGB color
- `resolved`: Whether eliminated by resolution
- `assets`: Asset balances in this verse
- `seed`: RNG seed
"""
mutable struct Verse
    id::UInt64
    name::Symbol
    parent::Union{Nothing, Verse}
    children::Vector{Verse}
    fingerprint::UInt64
    color::NTuple{3, Float32}
    resolved::Bool
    assets::Dict{Symbol, Float64}
    seed::UInt64
end

function Verse(name::Symbol; parent::Union{Nothing, Verse}=nothing, seed::UInt64=GAY_SEED)
    id = splitmix64(seed ⊻ UInt64(hash(name)))
    fp = splitmix64(id)
    color = hash_color(seed, fp)
    Verse(id, name, parent, Verse[], fp, color, false, Dict{Symbol, Float64}(), seed)
end

function root_verse(; seed::UInt64=GAY_SEED)
    Verse(:Universe; seed=seed)
end

verse_fingerprint(v::Verse) = v.fingerprint
verse_color(v::Verse) = v.color

# ═══════════════════════════════════════════════════════════════════════════════
# Verse Operations
# ═══════════════════════════════════════════════════════════════════════════════

function partition(parent::Verse, child_names::Vector{Symbol}; seed::UInt64=GAY_SEED)
    children = Verse[]
    for (i, name) in enumerate(child_names)
        child_seed = splitmix64(seed ⊻ UInt64(i) ⊻ parent.id)
        child = Verse(name; parent=parent, seed=child_seed)
        push!(children, child)
    end
    parent.children = children
    children
end

function pushdown!(verse::Verse, asset::Symbol, amount::Float64)
    @assert amount > 0
    @assert !isempty(verse.children)
    current = get(verse.assets, asset, 0.0)
    @assert current >= amount
    verse.assets[asset] = current - amount
    for child in verse.children
        child.assets[asset] = get(child.assets, asset, 0.0) + amount
    end
    verse
end

function pullup!(verse::Verse, asset::Symbol, amount::Float64)
    @assert amount > 0
    @assert !isempty(verse.children)
    for child in verse.children
        @assert get(child.assets, asset, 0.0) >= amount
    end
    for child in verse.children
        child.assets[asset] -= amount
    end
    verse.assets[asset] = get(verse.assets, asset, 0.0) + amount
    verse
end

function resolve!(verse::Verse, surviving_child::Symbol)
    @assert !isempty(verse.children)
    survivor = nothing
    for child in verse.children
        if child.name == surviving_child
            survivor = child
        else
            child.resolved = true
        end
    end
    @assert survivor !== nothing
    verse.children = [survivor]
    survivor
end

function fingerprint_compatibility(v1::Verse, v2::Verse)
    xor_fp = v1.fingerprint ⊻ v2.fingerprint
    hamming = count_ones(xor_fp)
    1.0 - hamming / 64.0
end

end # module
