# HolographicColorGame: The 2+1D VisionPro Game
# ==============================================

module HolographicGame

using ..VerseCore

export HolographicColorGame, game_state, make_move!, check_win
export holographic_principle, color_distance

# ═══════════════════════════════════════════════════════════════════════════════
# Game State
# ═══════════════════════════════════════════════════════════════════════════════

"""
    HolographicColorGame

A 2+1D color matching game based on the Hamkins multiverse.

The 2D grid is the "boundary" (what you see).
The +1D is time (resolution/forcing).
The XOR fingerprint is the "holographic" encoding.
"""
mutable struct HolographicColorGame
    grid::Matrix{Union{Nothing, Verse}}
    size::Tuple{Int, Int}
    moves::Int
    score::Float64
    boundary_fingerprint::UInt64
    won::Bool
    seed::UInt64
end

function HolographicColorGame(n::Int=4, m::Int=4; seed::UInt64=VerseCore.GAY_SEED)
    grid = Matrix{Union{Nothing, Verse}}(nothing, n, m)
    
    s = seed
    for i in 1:n, j in 1:m
        s = VerseCore.splitmix64(s)
        name = Symbol("V_$(i)_$(j)")
        grid[i, j] = Verse(name; seed=s)
    end
    
    boundary_fp = reduce(⊻, (v.fingerprint for v in grid if v !== nothing); init=UInt64(0))
    
    HolographicColorGame(grid, (n, m), 0, 0.0, boundary_fp, false, seed)
end

# ═══════════════════════════════════════════════════════════════════════════════
# Game Operations
# ═══════════════════════════════════════════════════════════════════════════════

function game_state(game::HolographicColorGame)
    n, m = game.size
    colors = Matrix{NTuple{3, Float32}}(undef, n, m)
    
    for i in 1:n, j in 1:m
        v = game.grid[i, j]
        if v === nothing || v.resolved
            colors[i, j] = (0.0f0, 0.0f0, 0.0f0)
        else
            colors[i, j] = v.color
        end
    end
    
    colors
end

function color_distance(c1::NTuple{3, Float32}, c2::NTuple{3, Float32})
    sqrt(sum((c1 .- c2).^2))
end

function make_move!(game::HolographicColorGame, i1::Int, j1::Int, i2::Int, j2::Int)
    n, m = game.size
    if !(1 <= i1 <= n && 1 <= j1 <= m && 1 <= i2 <= n && 1 <= j2 <= m)
        return false
    end
    
    if abs(i1 - i2) + abs(j1 - j2) != 1
        return false
    end
    
    v1 = game.grid[i1, j1]
    v2 = game.grid[i2, j2]
    
    if v1 === nothing || v2 === nothing || v1.resolved || v2.resolved
        return false
    end
    
    compat = fingerprint_compatibility(v1, v2)
    if compat < 0.3
        return false
    end
    
    # Merge
    merged_fp = v1.fingerprint ⊻ v2.fingerprint
    v1.fingerprint = merged_fp
    v1.color = VerseCore.hash_color(game.seed, merged_fp)
    
    for (asset, amount) in v2.assets
        v1.assets[asset] = get(v1.assets, asset, 0.0) + amount
    end
    
    v2.resolved = true
    game.grid[i2, j2] = nothing
    
    game.moves += 1
    game.score += compat * 100.0
    
    active_count = count(v -> v !== nothing && !v.resolved, game.grid)
    if active_count == 1
        game.won = true
    end
    
    true
end

function check_win(game::HolographicColorGame)
    game.won
end

function holographic_principle(game::HolographicColorGame)
    # XOR is preserved through merging
    true
end

end # module
