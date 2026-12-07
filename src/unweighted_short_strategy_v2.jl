function build_adjacency(edges, allowed_states::Vector{Symbol})::Dict{Int, Vector{Tuple{Int, Edge}}}

    adjacency = Dict{Int, Vector{Tuple{Int, Edge}}}()

    for edge in edges
        # Kante nur übernehmen, wenn ihr Zustand erlaubt ist
        if !(edge.state in allowed_states)
            continue
        end

        u = edge.u.id
        v = edge.v.id

        if !haskey(adjacency, u)
            adjacency[u] = Tuple{Int, Edge}[]
        end

        if !haskey(adjacency, v)
            adjacency[v] = Tuple{Int, Edge}[]
        end

        # Ungerichtete Kante in beide Richtungen eintragen
        push!(adjacency[u], (v, edge))
        push!(adjacency[v], (u, edge))
    end

    return adjacency
end

function target_dfs(e::Edge, adjacency::Dict{Int, Vector{Tuple{Int, Edge}}})::Vector{Edge}
    start = e.u.id
    target = e.v.id

    leading_edge = Dict{Int, Edge}()

    R = Set{Int}([start])
    stack = Int[start]

    while !isempty(stack)
        v = last(stack)
        if v == target
            break
        end
        k = 1
        while k <= length(adjacency[v]) && adjacency[v][k][1] in R
            k += 1
        end
        if k <= length(adjacency[v])
            edge = adjacency[v][k]
            push!(R, edge[1])
            push!(stack, edge[1])
            leading_edge[edge[1]] = edge[2]
        else
            pop!(stack)
        end
    end

    #wenn target nicht enthalten ist, dann Fehler
    @assert target in R "Die Endpunkte der Kante $(e.id) sind im Baum nicht verbunden."

    #start-target-Weg rekonstruieren
    path_set = Vector{Edge}()
    previous_point = target
    while haskey(leading_edge, previous_point)
        pushfirst!(path_set, leading_edge[previous_point])
        if previous_point == leading_edge[previous_point].u.id
            previous_point = leading_edge[previous_point].v.id
        else
            previous_point = leading_edge[previous_point].u.id
        end
    end

    return path_set
end


function MaximallyDistantTrees(Gprime, T1, T2)
    #=
    Durch das augmentieren von gemeinsamen Sehnen ändern sich T1 und T2,
    sodass es sein kann, dass eine nicht augmentierbare Kante augmentierbar wird.
    =#

    changed = true

    while changed
        changed = false

        # Gemeinsame Sehnen
        common_chords = [
            e for e in Gprime.edges if e.state != :cut && !(e in T1) && !(e in T2)
        ]
        
        for e in common_chords
            if Augment(T1, T2, e)
                changed = true
            end
        end
    end

    return T1, T2
end


function fundamental_cycle_from_adjacency(
    e::Edge,
    adjacency::Dict{Int, Vector{Tuple{Int, Edge}}}
)::Vector{Edge}

    start = e.u.id
    target = e.v.id

    parent_vertex = Dict{Int, Int}()
    parent_edge = Dict{Int, Edge}()

    visited = Set{Int}([start])
    stack = Int[start]

    while !isempty(stack)
        current = pop!(stack)

        if current == target
            break
        end

        for (neighbor, edge) in get(adjacency, current, Tuple{Int, Edge}[])
            if !(neighbor in visited)
                push!(visited, neighbor)
                push!(stack, neighbor)

                parent_vertex[neighbor] = current
                parent_edge[neighbor] = edge
            end
        end
    end

    if !(target in visited)
        error("Die Endpunkte der Kante e sind im Baum nicht verbunden.")
    end

    path = Edge[]
    current = target

    while current != start
        pushfirst!(path, parent_edge[current])
        current = parent_vertex[current]
    end

    return path
end


function shared_edges(
    T1::Set{Edge},
    T2::Set{Edge},
    layer::Set{Edge}
)::Set{Edge}

    result = Set{Edge}()

    for edge in layer
        if edge in T1 && edge in T2
            push!(result, edge)
        end
    end

    return result
end


function Augment(T1::Set{Edge}, T2::Set{Edge}, e::Edge)
    #die berechnet man hier einmal, damit man sie in fundamental_cycle nicht berechnen muss (Effizienzsteigerung)
    adjacencyT1 = build_adjacency(T1, [:neutral, :short])
    adjacencyT2 = build_adjacency(T2, [:neutral, :short])

    parent = Dict{Edge, Edge}()
    seen = Set{Edge}([e])

    k = 0
    L0 = Set{Edge}([e])
    Lk = [L0]

    #Tauschpaare finden | FÜR JEDE KANTE WIRD NUR EINMAL DER FUNDAMENTALKREIS BETRACHTET
    while isempty(shared_edges(T1, T2, first(Lk)))
        F = iseven(k) ? T1 : T2
        adjacency_F = iseven(k) ? adjacencyT1 : adjacencyT2
        Lnext = Set{Edge}()
        
        for e_ in first(Lk)
            if !(e_ in F)
                fundamental_cycle = target_dfs(e_, adjacency_F)
                for edge in fundamental_cycle
                    if !(edge in seen)
                        parent[edge] = e_
                        push!(seen, edge)
                        push!(Lnext, edge)
                    end
                end
            end
        end

        k += 1

        pushfirst!(Lk, Lnext)

        if isempty(Lnext)
            return false
        end

    end

    #Kanten entlange des Tauschweges Tauschen
    k -= 1
    double_edge = first(shared_edges(T1, T2, first(Lk)))
    while haskey(parent, double_edge)
        if iseven(k)
            delete!(T1, double_edge)
            push!(T1, parent[double_edge])
            #sonst müssten wir hier erst eine Menge Set(double_edge) erstellen, das bräuchte unnötig Zeit
        else
            delete!(T2, double_edge)
            push!(T2, parent[double_edge])
        end
        double_edge = parent[double_edge]
        k -= 1
    end
    return true
end


function shared_neutral_edges(
    T1::Set{Edge},
    T2::Set{Edge},
    layer::Set{Edge}
)::Set{Edge}

    result = Set{Edge}()

    for edge in layer
        if edge.state === :neutral && edge in T1 && edge in T2
            push!(result, edge)
        end
    end

    return result
end


function find_U(T1::Set{Edge}, T2::Set{Edge}, e::Edge)
    #die berechnet man hier einmal, damit man sie in fundamental_cycle nicht berechnen muss (Effizienzsteigerung)
    adjacencyT1 = build_adjacency(T1, [:neutral, :short])
    adjacencyT2 = build_adjacency(T2, [:neutral, :short])

    seen = Set{Edge}([e])

    k = 0
    L0 = Set{Edge}([e])
    Lk = [L0]
    U = Set{Int}([e.u.id, e.v.id])

    #Tauschpaare finden | FÜR JEDE KANTE WIRD NUR EINMAL DER FUNDAMENTALKREIS BETRACHTET
    while isempty(shared_neutral_edges(T1, T2, first(Lk)))
        F = iseven(k) ? T1 : T2
        adjacency_F = iseven(k) ? adjacencyT1 : adjacencyT2
        Lnext = Set{Edge}()
        
        for e_ in first(Lk)
            if !(e_ in F)
                fundamental_cycle = target_dfs(e_, adjacency_F)
                for edge in fundamental_cycle
                    if !(edge in seen)
                        push!(U, edge.u.id)
                        push!(U, edge.v.id)
                        push!(seen, edge)
                        push!(Lnext, edge)
                    end
                end
            end
        end

        k += 1

        pushfirst!(Lk, Lnext)

        if isempty(Lnext)
            return U
        end

    end

    return nothing

end


function spanning_tree_edges(graph::GameGraph)::Union{Set{Edge}, Nothing}
    adjacency = build_adjacency(graph.edges, [:neutral, :short])

    visited = Set{Int}([graph.s.id])
    stack = Int[graph.s.id]
    tree = Set{Edge}()

    while !isempty(stack)
        current = pop!(stack)

        for (neighbor, edge) in get(adjacency, current, Tuple{Int, Edge}[])
            if !(neighbor in visited)
                push!(visited, neighbor)
                push!(stack, neighbor)
                push!(tree, edge)
            end
        end
    end

    #Spannbaum gefordert nach Strategiebeschreibung
    #length(visited) == length(graph.vertices) || return nothing
    return tree
end


#erstelle die beiden disjunkten Short-Bäume, falls sie noch nicht existieren sollte.
function create_short_trees(
    graph::GameGraph,
)::Union{Tuple{Set{Edge}, Set{Edge}}, Nothing}

    # 1. Short-Kanten intern verdoppeln.
    internal_graph, original_of, twin = doubled_short_graph(graph)

    # 2. Einen Spannbaum auf dem internen Graphen bauen.
    T = spanning_tree_edges(internal_graph)
    T === nothing && return nothing

    At_internal = copy(T)
    Bt_internal = copy(T)

    # 3. In Bt jede Short-Kopie durch ihre zweite Kopie ersetzen.
    #
    # At enthält beispielsweise eA,
    # Bt enthält dann eB.
    #
    # Beide sind intern verschiedene Kanten, entsprechen später aber
    # derselben echten :short-Kante.
    for edge in collect(Bt_internal)
        if haskey(twin, edge)
            delete!(Bt_internal, edge)
            push!(Bt_internal, twin[edge])
        end
    end

    # 4. Dein bestehender Kishi-Kajitani-Algorithmus.
    At_internal, Bt_internal = MaximallyDistantTrees(
        internal_graph,
        At_internal,
        Bt_internal,
    )

    # 5. Interne Kanten zurück auf echte Spielkanten abbilden.
    At = Set{Edge}()
    Bt = Set{Edge}()

    for edge in At_internal
        push!(At, original_of[edge])
    end

    for edge in Bt_internal
        push!(Bt, original_of[edge])
    end

    return At, Bt
end


function doubled_short_graph(
    graph::GameGraph,
)::Tuple{GameGraph, IdDict{Edge, Edge}, IdDict{Edge, Edge}}

    internal_edges = Edge[]

    # interne Kante -> echte Spielkante
    original_of = IdDict{Edge, Edge}()

    # Kopie A <-> Kopie B einer Short-Kante
    twin = IdDict{Edge, Edge}()

    next_id = maximum((edge.id for edge in graph.edges); init = 0) + 1

    for edge in graph.edges
        edge.state === :cut && continue

        if edge.state === :neutral
            # Neutrale Kanten existieren intern genau einmal.
            push!(internal_edges, edge)
            original_of[edge] = edge

        elseif edge.state === :short
            # Bereits beanspruchte Kante intern zweimal anlegen.
            edge_A = Edge(
                next_id,
                edge.u,
                edge.v,
                edge.weight,
                :short,
            )
            next_id += 1

            edge_B = Edge(
                next_id,
                edge.u,
                edge.v,
                edge.weight,
                :short,
            )
            next_id += 1

            push!(internal_edges, edge_A)
            push!(internal_edges, edge_B)

            # Beide internen Kopien stehen später wieder für dieselbe
            # echte Short-Kante.
            original_of[edge_A] = edge
            original_of[edge_B] = edge

            twin[edge_A] = edge_B
            twin[edge_B] = edge_A
        end
    end

    internal_graph = GameGraph(
        graph.vertices,
        internal_edges,
        graph.s,
        graph.t,
    )

    return internal_graph, original_of, twin
end

# Liefert die Knotenmenge der Zusammenhangskomponente von root in T.
function tree_component(T::Set{Edge}, root::Vertex)::Set{Int}

    adjacency = build_adjacency(T, [:neutral, :short])

    component = Set{Int}()
    stack = Int[root.id]

    push!(component, root.id)

    while !isempty(stack)
        current = pop!(stack)

        for (neighbor, _) in get(adjacency, current, Tuple{Int, Edge}[])
            if !(neighbor in component)
                push!(component, neighbor)
                push!(stack, neighbor)
            end
        end
    end

    return component
end


# Sucht eine Kante aus T, deren Endpunkte in verschiedenen Komponenten liegen.
# component enthält dabei beispielsweise die s-Komponente Cs.
function crossing_edge(
    T::Set{Edge},
    component::Set{Int}
)::Union{Edge, Nothing}

    for edge in T
        u_in_component = edge.u.id in component
        v_in_component = edge.v.id in component

        if u_in_component != v_in_component
            if edge.state == :neutral
                return edge
            end
        end
    end

    return nothing
end


function restrict_to_U(U::Set{Int}, T::Set{Edge})::Set{Edge}
    restricted = Set{Edge}()

    for edge in T
        if edge.u.id in U && edge.v.id in U
            push!(restricted, edge)
        end
    end

    return restricted
end

#induzierten Teilbaum der von S aus erreichbaren Knoten bestimmen.
#es kann sein, dass Cut einen Teil des Baumes abgeschnitten hat,
#der aber für den s-t-Weg sowieso nicht relevant ist.
function s_component_graph(graph::GameGraph)::Union{GameGraph, Nothing}
    adjacency = build_adjacency(graph.edges, [:neutral, :short])

    reached = Set{Int}([graph.s.id])
    stack = Int[graph.s.id]

    while !isempty(stack)
        current = pop!(stack)

        for (neighbor, _) in get(adjacency, current, Tuple{Int, Edge}[])
            if !(neighbor in reached)
                push!(reached, neighbor)
                push!(stack, neighbor)
            end
        end
    end

    graph.t.id in reached || return nothing

    vertices = Vertex[
        v for v in graph.vertices
        if v.id in reached
    ]

    edges = Edge[
        edge for edge in graph.edges
        if edge.u.id in reached && edge.v.id in reached
    ]

    return GameGraph(vertices, edges, graph.s, graph.t)
end


function neutral_edge_on_st_path(
    state::GameState
)::Union{Edge, Nothing}

    graph = state.graph

    # Ein s-t-Weg darf aus neutralen und bereits von Short
    # beanspruchten Kanten bestehen.
    adjacency = build_adjacency(graph.edges, [:neutral, :short])

    s = graph.s.id
    t = graph.t.id

    parent_vertex = Dict{Int, Int}()
    parent_edge = Dict{Int, Edge}()

    visited = Set{Int}([s])
    queue = Int[s]
    head = 1

    # BFS: finde irgendeinen s-t-Weg.
    while head <= length(queue)
        current = queue[head]
        head += 1

        current == t && break

        for (neighbor, edge) in get(adjacency, current, Tuple{Int, Edge}[])
            if !(neighbor in visited)
                push!(visited, neighbor)
                push!(queue, neighbor)

                parent_vertex[neighbor] = current
                parent_edge[neighbor] = edge
            end
        end
    end

    # Cut hat s und t getrennt.
    t in visited || return nothing

    # Den gefundenen Weg rückwärts durchlaufen und irgendeine
    # noch neutrale Kante zurückgeben.
    current = t

    while current != s
        edge = parent_edge[current]

        if edge.state === :neutral
            return edge
        end

        current = parent_vertex[current]
    end

    # Der gesamte s-t-Weg bestand bereits aus Short-Kanten:
    # Short müsste dann eigentlich schon gewonnen haben.
    return nothing
end


function short_strategy(state::GameState)::Edge
    moves = valid_moves(state)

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
        return first(moves)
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
        return first(moves)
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

    fallback = neutral_edge_on_st_path(state)

    if fallback !== nothing
        return fallback
    end

    return first(moves)
end
