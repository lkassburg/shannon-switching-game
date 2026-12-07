const TEAM_NAME::String = "RonaldoIstDerGOAT"


# ------------------------------
# Hilfsfunktionen für weighted_short
# ------------------------------

function all_st_paths_in_U(graph::GameGraph, U::Set{Int}, allowed_states::Vector{Symbol} = [:neutral, :short])::Vector{Tuple{Vector{Edge}, Float64}}

    s = graph.s.id
    t = graph.t.id

    #Kantenmenge des induzierten Teilgraphen von U bestimmen
    edges_in_U = Edge[
        edge for edge in graph.edges
        if edge.u.id in U && edge.v.id in U
    ]

    #Adjazenzliste für induzierten Teilgraphen erstellen
    adjacency = build_adjacency(edges_in_U, allowed_states)

    #Kanten in jeder einzelnen Adjazenzliste nach ID sortieren (keinen einfluss auf Ergebnis, aber damit erhält man alle möglichen Knoten.)
    for neighbors in values(adjacency)
        sort!(neighbors; by = entry -> entry[2].id)
    end

    paths = Tuple{Vector{Edge}, Float64}[]

    function step(current_edge_path::Vector{Edge}, current_vertex_path::Vector{Int}, current_weight::Float64, v::Int, t::Int)
        if v == t
            push!(paths, (copy(current_edge_path), current_weight))
            return
        end
        
        neighbors = get(adjacency, v, Tuple{Int, Edge}[])
        for edge in neighbors
            if !(edge[1] in current_vertex_path)
                cep_next = copy(current_edge_path)
                push!(cep_next, edge[2])
                cvp_next = copy(current_vertex_path)
                push!(cvp_next, edge[1])
                #Float64 unveränderlich, muss nicht kopiert werden.
                cw_next = current_weight + edge[2].weight
                step(cep_next, cvp_next, cw_next, edge[1], t)
            end
        end
    end

    empyt_path = Vector{Edge}()
    step(empyt_path, Int[s], 0.0, s, t)

    return paths

end

function avg_path_cost(edge::Edge, paths::Vector{Tuple{Vector{Edge}, Float64}})::Float64
    cost_sum = 0
    path_count = 0

    for path in paths
        if !(edge in path[1])
            cost_sum += path[2]
            path_count += 1
        end
    end
    if path_count != 0
        return cost_sum / path_count
    end
    return 1000.0
end

function rare_avg_path_cost(paths::Vector{Tuple{Vector{Edge}, Float64}})::Union{Float64, Nothing}
    cost_sum = 0
    path_count = 0

    for path in paths
        cost_sum += path[2]
        path_count += 1
    end
    if path_count != 0
        return cost_sum / path_count
    end
    return nothing
end

function adjusted_short_pct(edge::Edge, paths::Vector{Tuple{Vector{Edge}, Float64}})
    sum = 0
    for path in paths
        if edge in path[1]
            amount_short_edges = count(path_edge -> path_edge.state === :short, path[1]) + 1
            amount_neutral_edges = max(count(path_edge -> path_edge.state === :neutral, path[1]) - 1, 0)
            total_edges = length(path[1])
            value = 1/(1+path[2]) * (amount_short_edges / total_edges)^2 * 1/(1+amount_neutral_edges)
            sum += value
        end
    end
    return sum
end

function short_dependence(edge::Edge, paths::Vector{Tuple{Vector{Edge}, Float64}})
    sum = 0
    for path in paths
        if !(edge in path[1])
            amount_short_edges = count(path_edge -> path_edge.state === :short, path[1])
            amount_neutral_edges = count(path_edge -> path_edge.state === :neutral, path[1])
            total_edges = length(path[1])
            value = 1/(1+path[2]) * (amount_short_edges / total_edges)^2 * 1/(1+amount_neutral_edges)
            sum += value
        end
    end
    return sum
end

function rare_short_dependence(paths::Vector{Tuple{Vector{Edge}, Float64}})
    sum = 0
    for path in paths
        amount_short_edges = count(path_edge -> path_edge.state === :short, path[1])
        amount_neutral_edges = count(path_edge -> path_edge.state === :neutral, path[1])
        total_edges = length(path[1])
        value = 1/(1+path[2]) * (amount_short_edges / total_edges)^2 * 1/(1+amount_neutral_edges)
        sum += value
    end
    return sum
end

function analyse_paths(edges, paths::Vector{Tuple{Vector{Edge}, Float64}})
    values = Vector{Tuple{Edge, Vector{Float64}}}()

    path_cost = rare_avg_path_cost(paths)
    if path_cost === nothing
        return nothing
    end

    rare_short_dependence_ = rare_short_dependence(paths)

    for edge in edges
        if edge.state === :short || edge.state === :cut
            continue
        end
        cost_avg = avg_path_cost(edge, paths) - path_cost
        short_pct = adjusted_short_pct(edge, paths)
        short_dependence_ = rare_short_dependence_ - short_dependence(edge, paths)
        push!(values, (edge, Vector{Float64}([cost_avg, short_pct, short_dependence_])))
    end

    return values
end

function optimal_edge(edges, paths::Vector{Tuple{Vector{Edge}, Float64}}, fallback_edge::Edge)

    analysis_result = analyse_paths(edges, paths)

    analysis_result === nothing && return fallback_edge
    isempty(analysis_result) && return fallback_edge

    cost_avg = Vector{Tuple{Edge, Float64}}()
    short_pct = Vector{Tuple{Edge, Float64}}()
    short_dependence = Vector{Tuple{Edge, Float64}}()
    for edge in analysis_result
        push!(cost_avg, (edge[1], edge[2][1]))
        push!(short_pct, (edge[1], edge[2][2]))
        push!(short_dependence, (edge[1], edge[2][3]))
    end
        
    #sortiere & normiere die Kanten nach Werten -> Werte zwischen 0 und 1
    
    maximum_cost_avg = maximum(x -> x[2], cost_avg)
    minimum_cost_avg = minimum(x -> x[2], cost_avg)
    if maximum_cost_avg != minimum_cost_avg
        for i in eachindex(cost_avg)
            edge, value = cost_avg[i]

            normalized_value = (value - minimum_cost_avg) / (maximum_cost_avg - minimum_cost_avg)

            cost_avg[i] = (edge, normalized_value)
        end
    end

    maximum_short_pct = maximum(x -> x[2], short_pct)
    minimum_short_pct = minimum(x -> x[2], short_pct)
    if maximum_short_pct != minimum_short_pct
        for i in eachindex(short_pct)
            edge, value = short_pct[i]
            
            normalized_value = (value - minimum_short_pct) / (maximum_short_pct - minimum_short_pct)

            short_pct[i] = (edge, normalized_value)
        end
    end

    maximum_short_dependence = maximum(x -> x[2], short_dependence)
    minimum_short_dependence = minimum(x -> x[2], short_dependence)
    if maximum_short_dependence != minimum_short_dependence
        for i in eachindex(short_dependence)
            edge, value = short_dependence[i]
            
            normalized_value = (value - minimum_short_dependence) / (maximum_short_dependence - minimum_short_dependence)

            short_dependence[i] = (edge, normalized_value)
        end
    end

    best_edge = nothing
    best_score = -Inf

    for k in eachindex(cost_avg)
        score = 0.4 * cost_avg[k][2] + 0.3 * short_pct[k][2] + 0.3 * short_dependence[k][2]
        if score > best_score
            best_score = score
            best_edge = cost_avg[k][1]
        end
    end

    if best_edge === nothing
        return fallback_edge
    end
    return best_edge
end

# ------------------------------
# Wettbewerbsschnittstelle
# ------------------------------

function weighted_short(state::GameState)::Edge
    #moves = valid_moves(state)
    moves = Edge[
        edge for edge in state.graph.edges
        if edge.state === :neutral
    ]

    # Sofort gewinnen, falls eine neutrale direkte s-t-Kante existiert.
    for edge in moves
        connects_s_t =
            (edge.u.id == state.graph.s.id && edge.v.id == state.graph.t.id) ||
            (edge.u.id == state.graph.t.id && edge.v.id == state.graph.s.id)

        if connects_s_t
            return edge
        end
    end

    @assert !isempty(moves) "short_strategy wurde aufgerufen, obwohl keine gültigen Züge existieren."

    history = state.history

    #letzte Kante wieder zum Graphen hinzufügen
    if isempty(history)
        e_ = Edge(-1, state.graph.s, state.graph.t, 0.0, :neutral)
    else
        for (player, edge) in Iterators.reverse(state.history) #Iterators.reverse durchläuft Array rückwärts
            if player === :cut
                e_ = edge
                break
            end
        end
    end

    #Kopie der entfernten Kante erstellen mit state :neutral
    e_ = Edge(e_.id, e_.u, e_.v, e_.weight, :neutral)
    
    #Edges Liste kopieren und dann einen neuen Graphen mit der kopierten Liste erstellen
    working_edges = [e for e in state.graph.edges if e.state != :cut]
    push!(working_edges, e_)

    G_ = GameGraph(
        state.graph.vertices,
        working_edges,
        state.graph.s,
        state.graph.t
    )

    G_ = s_component_graph(G_)
    if G_ === nothing
        return first(moves)
    end

    #disjunkte Bäume bauen
    trees = create_short_trees(G_)

    if trees === nothing
        error("""
        create_short_trees scheitert vor find_U.

        Letzte virtuelle Cut-Kante:
        e$(e_.id) = ($(e_.u.id), $(e_.v.id))

        Der Algorithmus würde sonst auf first(moves) zurückfallen:
        e$(first(moves).id) = ($(first(moves).u.id), $(first(moves).v.id))

        Aktuelle legalen Züge:
        $([
            "e$(edge.id)=($(edge.u.id),$(edge.v.id))"
            for edge in moves
        ])
        """)
    end

    At, Bt = trees


    #U bestimmen
    U = find_U(At, Bt, Edge(-2, state.graph.s, state.graph.t, 0.0, :neutral))

    if U === nothing
        G = state.graph
        U_all = Set(vertex.id for vertex in G.vertices)
        paths = all_st_paths_in_U(G, U_all, [:neutral, :short])

        return optimal_edge(moves, paths, first(moves))
    end

    At = restrict_to_U(U, At)
    Bt = restrict_to_U(U, Bt)

    #prüfen, ob neutrale Kanten disjunkt sind
    cross = intersect(At, Bt)
    for edge in intersect(At, Bt)
        if edge.state == :short
            delete!(cross, edge)
        end
    end
    if !isempty(cross)
        G = state.graph
        U_all = Set(vertex.id for vertex in G.vertices)
        paths = all_st_paths_in_U(G, U_all, [:neutral, :short])

        return optimal_edge(moves, paths, first(moves))
    end

    #eigenen Zug machen
    if e_ in At
        delete!(At, e_)

        Cs = tree_component(At, state.graph.s)
        b = crossing_edge(Bt, Cs)

        if b !== nothing
            return b
        end

    elseif e_ in Bt
        delete!(Bt, e_)

        Cs = tree_component(Bt, state.graph.s)
        b = crossing_edge(At, Cs)

        if b !== nothing
            return b
        end
    end

    G = state.graph
    U_all = Set(vertex.id for vertex in G.vertices)
    paths = all_st_paths_in_U(G, U_all, [:neutral, :short])

    return optimal_edge(moves, paths, first(moves))
end

function weighted_cut_alt(state::GameState)::Edge
    #moves = valid_moves(state)
    moves = Edge[
        edge for edge in state.graph.edges
        if edge.state === :neutral
    ]
    return first(moves)
end

function weighted_cut(state::GameState)::Edge
    #moves = valid_moves(state)
    moves = Edge[
        edge for edge in state.graph.edges
        if edge.state === :neutral
    ]

    G = state.graph
    U_all = Set(vertex.id for vertex in G.vertices)
    paths = all_st_paths_in_U(G, U_all, [:neutral, :short])

    return optimal_edge(moves, paths, first(moves))
end