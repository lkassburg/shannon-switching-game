module ShannonSwitching

# Zuerst Datenstrukturen und Spiellogik:
include("game.jl")
include("gui.jl")

# Danach Strategien, da sie valid_moves, GameState usw. benutzen:
include("unweighted_short_strategy_v2.jl")
include("weighted_short_strategy.jl")

# Erst einbinden, wenn die Funktion dort wirklich existiert:
# include("cut_strategy.jl")

export Vertex
export Edge
export GameGraph
export GameState

export new_game
export valid_moves
export make_move!
export check_winner
export random_graph

#=GUI=#
export is_s
export is_t
export is_big_vert
export status_string
export weight_string
export draw_small_vertex
export draw_big_vertex
export draw_neutral_edge
export draw_short_edge
export draw_neutral_curved_edge
export draw_short_curved_edge
export draw_weight_box
export bfs_distances
export fix_egde_ends
export construct_gamegraph
export absolut_edge_pos
export draw_gamegraph
export dist_point_edge
export run_game

export short_strategy
export create_short_trees
export target_dfs

export weighted_short_strategy
export all_st_paths_in_U

# Nur exportieren, wenn cut_strategy auch implementiert ist:
# export cut_strategy
end