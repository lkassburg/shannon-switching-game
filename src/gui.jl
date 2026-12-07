using Gtk4
using GtkObservables
using Cairo
using LinearAlgebra

const FIELD_WIDTH   = 1200     
const FIELD_HEIGHT  = 700

const SMALL_VERTEX_R = 6.5
const BIG_VERTEX_R   = 15

#Buckets
const BUCKET_S      = 1
const BUCKET_00_04  = 2
const BUCKET_04_05  = 3
const BUCKET1_05    = 4
const BUCKET2_05    = 5
const BUCKET_05_06  = 6
const BUCKET_06_10  = 7
const BUCKET_T      = 8

#Positions der Buckets (vertikale Streifen)
#Erster Wert ist prozentualer x Wert im Widget, vorher getestet mit width = 1200
#Zweiter Wert ist Abstand vom vertikalen Mittelpunkt, y-Range geht von Mitte minus dieser Wert bis Mitte plus diesen
const BUCKET_XPOS = Dict(
    BUCKET_S      => 100/1200, 
    BUCKET_00_04  => 225/1200,
    BUCKET_04_05  => 375/1200,
    BUCKET1_05    => 525/1200,
    BUCKET2_05    => 675/1200,
    BUCKET_05_06  => 825/1200,
    BUCKET_06_10  => 975/1200,
    BUCKET_T      => 1100/1200
)

#Asymmetrische Verschiebung in y-Richtung, damit Knoten unterschiedlicher Bucktes nicht aus gleicher
#Höhe sind und von Kanten durchquert werden.
const BUCKET_Y_OFFSET = Dict(
    BUCKET_S      => 0.0,        #s/t bleiben fix auf der Mittellinie, kein Offset nötig
    BUCKET_00_04  => 0.02,
    BUCKET_04_05  => -0.008,
    BUCKET1_05    => 0.01,        #0.5er-Buckets sind schon symmetrisch gesplittet, bei 0 lassen
    BUCKET2_05    => -0.01,
    BUCKET_05_06  => 0.012,
    BUCKET_06_10  => -0.02,
    BUCKET_T      => 0.0
)

const RELATIVE_BUCKET_HEIGHT = 650/764   #ertestet mit height = 764
const MAX_RELATIVE_VERT_DIST = 350/764    #maximaler Abstand zweier Knoten auf einem vertikalen Streifen (nötig für Optik, wenn wenig Knoten auf einem Streifen)
const CLICK_TOLERANCE        = 10
const WEIGHT_BOX_SPACE       = 7 
const CURVE_X_OFFSET_FACTOR  = 0.15

function is_s(x::Float64)::Bool    #Prüft über relative Position, ob jeweiliger Knoten der Startknoten (s) ist
    return x == BUCKET_XPOS[BUCKET_S]
end

function is_t(x::Float64)::Bool     #analog zu "is_s" für Endknoten (t)
    return x == BUCKET_XPOS[BUCKET_T]
end

function is_big_vert(x::Float64)::Bool
    is_s(x) || is_t(x)    
end

function status_string(state::GameState)::String
    !isnothing(state.winner) || return (state.current_player == :short ?
                                        "Short's turn" : "Cut's turn")
    state.winner == :short ? "Short wins!" : "Cut wins!"
end

function weight_string(state::GameState)::String
    weight = 0.0 
    
    for (player, edge) in state.history
        if player == :short
            weight += edge.weight
        end
    end

    weight = round(weight, digits = 1)
    return "Weight: $weight"
end

function draw_small_vertex(ctx, cx, cy)
    #Bugfix von Claude: Manchmal scheint nach dem Zeichnen, 
    #Pfad/ Pinsel (was auch immer) nicht ordentlich gewechselt zu werden.
    new_path(ctx)   
    
    set_source_rgb(ctx, 0.0, 0.0, 0.0)
    arc(ctx, cx, cy, SMALL_VERTEX_R, 0.0, 2π)
    fill(ctx)
end      
    
function draw_big_vertex(ctx, cx, cy, s::String)    # Malt Start und Target
    new_path(ctx)
    
    set_source_rgb(ctx, 0.75, 0.75, 0.75)
    set_line_width(ctx, 2.5)
    arc(ctx, cx, cy, BIG_VERTEX_R, 0.0, 2π)
    fill_preserve(ctx)      # "Erhält" den arc
    set_source_rgb(ctx, 0.0, 0.0, 0.0)
    stroke(ctx)
    select_font_face(ctx, "Sans", Cairo.FONT_SLANT_NORMAL,
                                  Cairo.FONT_WEIGHT_BOLD)
    set_font_size(ctx, 15.0)
    te = text_extents(ctx, s)
    move_to(ctx, cx - te[3]/2 - te[1], cy - te[4]/2 - te[2])
    show_text(ctx, s)   
end

function draw_neutral_edge(ctx, cx_1, cy_1, cx_2, cy_2)     #neutral-optic: grau, dünn
    new_path(ctx)
    
    set_source_rgb(ctx, 0.65, 0.65, 0.65)
    set_line_width(ctx, 2.5)
    move_to(ctx, cx_1, cy_1)
    line_to(ctx, cx_2, cy_2)
    stroke(ctx)
end

function draw_short_edge(ctx, cx_1, cy_1, cx_2, cy_2)   #short-optic: blau, etwas breiter
    new_path(ctx)

    set_source_rgb(ctx, 0.11, 0.08, 0.6)
    set_line_width(ctx, 3)
    move_to(ctx, cx_1, cy_1)
    line_to(ctx, cx_2, cy_2)
    stroke(ctx)
end

"""
Hab ich jz von Claude, wie man eine Kurve zeichnet, wurde uns ja nirgends gezeigt. 
Und außerdem, zieht der Kontrollpunkt nur an und die Kurve geht gar nicht durch, so
anscheinend quadratisch, weil eig 2 Kontrollpnkte.
"""
function draw_neutral_curved_edge(ctx, start_x, start_y, end_x, end_y, ctrl_x, ctrl_y)
    cp1_x = start_x + (2/3) * (ctrl_x - start_x)
    cp1_y = start_y + (2/3) * (ctrl_y - start_y)
    cp2_x = end_x   + (2/3) * (ctrl_x - end_x)
    cp2_y = end_y   + (2/3) * (ctrl_y - end_y)
    
    new_path(ctx)

    set_source_rgb(ctx, 0.65, 0.65, 0.65)
    set_line_width(ctx, 2.5)
    move_to(ctx, start_x, start_y)
    curve_to(ctx, cp1_x, cp1_y, cp2_x, cp2_y, end_x, end_y)
    stroke(ctx)
end

function draw_short_curved_edge(ctx, start_x, start_y, end_x, end_y, ctrl_x, ctrl_y)
    cp1_x = start_x + (2/3) * (ctrl_x - start_x)
    cp1_y = start_y + (2/3) * (ctrl_y - start_y)
    cp2_x = end_x   + (2/3) * (ctrl_x - end_x)
    cp2_y = end_y   + (2/3) * (ctrl_y - end_y)
    
    new_path(ctx)

    set_source_rgb(ctx, 0.11, 0.08, 0.6)
    set_line_width(ctx, 3)
    move_to(ctx, start_x, start_y)
    curve_to(ctx, cp1_x, cp1_y, cp2_x, cp2_y, end_x, end_y)
    stroke(ctx)
end

function draw_weight_box(ctx, cx, cy, weight::Float64)
    new_path(ctx)
    weight_str = string(round(weight, digits = 1))

    select_font_face(ctx, "Sans", Cairo.FONT_SLANT_NORMAL, Cairo.FONT_WEIGHT_BOLD)
    set_font_size(ctx, 10)
    te = text_extents(ctx, weight_str)

    box_width  = te[3] + WEIGHT_BOX_SPACE
    box_height = te[4] + WEIGHT_BOX_SPACE

    #reactangle() nimmt obere linke Ecke und Funktion bekommt Mittelpunkt der Kante
    top_left_x = cx - box_width / 2
    top_left_y = cy - box_height / 2

    set_source_rgb(ctx, 1, 1, 1)
    set_line_width(ctx, 1.5)
    rectangle(ctx, top_left_x, top_left_y, box_width, box_height)
    fill_preserve(ctx)
    set_source_rgb(ctx, 0, 0, 0)
    stroke(ctx)
    
    move_to(ctx, cx - te[3]/2 - te[1], cy - te[4]/2 - te[2])
    show_text(ctx, weight_str)
end

function bfs_distances(graph::GameGraph, r::Vertex)::Dict{Int, Int}     #hätte man auch in "construct_gamegraph" rein schreiben können
    R = Dict{Int, Int}(r.id => 0)  #Speichert Knoten-ID und Abstand zur Wurzel
    Q = Vertex[r]   #Queue arbietet mit vertices, da get_neighbors vertices braucht
    allowed_states = [:neutral, :short, :cut]   #braucht eigentlich nur :neutral, da es am Anfnag nur Funktion ausgeführt

    while !isempty(Q)
        v = first(Q)
        i = 1

        neighbors = get_neighbors(graph, v, allowed_states)

        while i <= length(neighbors) && haskey(R, neighbors[i].id)
            i += 1
        end

        if i <= length(neighbors)
            w = neighbors[i]
            R[w.id] = R[v.id] + 1
            push!(Q, w)
        else
            popfirst!(Q)
        end
    end

    return R
end

"""
    fix_egde_ends
 Gibt endgültigen Kantenenden zurück auf dem Canvas.
 Gehört eigentlich zu "construct_gamegraph", also von Funktion.
 Aber benötigt die festen Positionen der Endknoten der Kante,
 diese werden erst in "draw_gamegraph" bestimmt.

 Kürzt Kanten-Enden, damit diese nicht in Knoten hinein ragen.
 Berechnet Richtungsvektor, normiert diesen und gibt Tupel mit Änderungen
 aller Koordinaten zurück. Änderung abhängig von Knotengröße (s/ t oder nicht).
 Der Funktion muss über big_v1/ big_v2 mitgegeben werden ob der jeweilige Knoten s/ t ist.
 Das wird nämlich über rekative Position bestimmt, die "fix_egde_ends" nicht kennt.

 Man hätte zuerst die Kanten und dann die Knoten zeichnen können. Ich muss aber 
 erkennen könne, ob andere Kanten die Knoten schneiden um Kanten zu biegen.
 Wenn ich die Funktion dafür hab, braucht mans nicht mehr, lasse es aber einfach so.
"""
function fix_egde_ends(x1::Float64, y1::Float64, r1::Float64, x2::Float64, y2::Float64, r2::Float64)::Tuple{Vector{Float64}, Vector{Float64}}
    e_start = [x1, y1]  #e für edge
    e_end  = [x2, y2] 

    vec = e_end - e_start     #Richtungsvektor der Kante
    vec_len = norm(vec)
    vec_normed = vec / vec_len

    fixed_start = e_start + r1 * vec_normed
    fixed_end   = e_end   - r2 * vec_normed 

    return fixed_start, fixed_end
end

function construct_gamegraph(graph::GameGraph)  #Ausgabe kann man hinschreiben wenn ich fertig bin
 #Berechnung der Knotenpositionen
  #Einteilung in Buckets/ vertikale Streifen auf dem Spielfeld
    dist_s = bfs_distances(graph, graph.s)
    dist_t = bfs_distances(graph, graph.t)

    relative_dist = Dict{Int, Float64}()    #Maß für Position von v auf Strecke von s zu t

    for id in keys(dist_s)
        relative_dist[id] = dist_s[id] / (dist_s[id] + dist_t[id])
    end

    #teilt Knoten in vertikale Streifen ein
    function get_bucket(x::Float64)::Int
        x == 0 && return BUCKET_S     
        x == 0.5 && return BUCKET1_05     
        x == 1 && return BUCKET_T      
        
        buckets = [0.4, 0.5, 0.6]       #Buckets 2 (00_04), 3 (04_05), 6 (05_06), 7 (06_10)
        b = searchsortedfirst(buckets, x)
        
        b == 1 && return BUCKET_00_04  #Bucket für s muss übersprungen werden
        b == 2 && return BUCKET_04_05
        b == 3 && return BUCKET_05_06   #0.5er Buckets und s muss übersprungen werden
        b == 4 && return BUCKET_06_10

    end

    vertex_bucket = Dict{Int, Int}()    #Knoten-ID bekommt Bucket zugewiesen, 0.5er aufgeteilt
    i = 0                               #Um IDs aus 0.5er Bucket auf 2 Buckets gleich zu verteilen

    #0.5er Bucket in 2 aufteilen, da meisten Knoten relative dist von 0.5 haben
    for (id, dist) in relative_dist
        bucket = get_bucket(dist)
        
        if bucket == BUCKET1_05
            if i % 2 == 0   #mod 2 um abwechselnd beiden Buckets zu befüllen
                vertex_bucket[id] = BUCKET1_05
            else
                vertex_bucket[id] = BUCKET2_05
            end
            i += 1
        else
            vertex_bucket[id] = bucket
        end 
    end

    """
        optimize_buckets(vb::Dict{Int, Int}, d::Dict{Int, Float64}, b1::Int, b2::Int)::Dict{Int, Int}     
    
    Gleicht 2 Buckets (in der Anwendung Nachbarn) mit gewisser Toleranz aus.
    Es werden die vertices rübergeschoben, die am ehesten bzw. realitve dist im anderen
    Bucket wären.

    vb bekommt vertex_bucket
    d bekommt relative_dist
    """
    function optimize_buckets(vb::Dict{Int, Int}, d::Dict{Int, Float64}, b1::Int, b2::Int)::Dict{Int, Int}     
        @assert b1 < b2 "Erster Bucket ($b1) muss vor zweitem Bucket ($b2) liegen."
        
        #Arrays für Buckets anlegen um nach relative_dist zu sortieren
        b1_vertices = [id for (id, bucket) in vb if bucket == b1]
        b2_vertices = [id for (id, bucket) in vb if bucket == b2]
        
        tolerance = 0.3
        
        b1_count = length(b1_vertices)
        b2_count = length(b2_vertices)
        min_vertices = Int(ceil((b1_count + b2_count) * tolerance))     #ceil rundet auf

        if min(b1_count, b2_count) >= min_vertices  #prüft ob beide Buckets Toleranz bereits erfüllen
            return vb
        end

        if b1_count >= b2_count     #aus h_bucket (higher) soll die gewünschte Anzahl Knoten iin den anderen Bucket (Dict überabeiten)
            h_bucket = sort!(b1_vertices, by = id -> d[id], rev = true)
            target_bucket = b2
            vertices_to_shift = min_vertices - b2_count
        else
            h_bucket = sort!(b2_vertices, by = id -> d[id])
            target_bucket = b1
            vertices_to_shift = min_vertices - b1_count
        end

        optimized_buckets = copy(vb)

        for i in 1:vertices_to_shift
            id = h_bucket[i]
            optimized_buckets[id] = target_bucket
        end
    
        return optimized_buckets
    end

    #äußeren Buckets ausgleichen
    optimized_vb = optimize_buckets(vertex_bucket, relative_dist, 2, 3)
    optimized_vb = optimize_buckets(optimized_vb, relative_dist, 6, 7)

    #halb äußere und innere Buckets ausgleichen
    optimized_vb = optimize_buckets(optimized_vb, relative_dist, 3, 4)
    optimized_vb = optimize_buckets(optimized_vb, relative_dist, 5, 6)

    
    #Tatsächliche Berechnungen der Positionen der Knoten innerhalb eines Buckets
    #Die Funktion gibt die Positionen nicht fix an, müssen dann mit Höhe und Breite des Widgets verarbeitet werden
    id_to_vertex = Dict(v.id => v for v in graph.vertices)  #IDs müssen hier das erste Mal zurück zu Knoten geführt werden, um "get_neighbors" zu verwenden
    
    function vert_pos_in_bucket(vb::Dict{Int, Int}, b::Int)::Dict{Int, Tuple{Float64, Float64}}
        verts_in_b = [id for (id, bucket) in vb if bucket == b]

        #Knoten absteigend nach Grad sortiert, um dann Streifen von der Mitte aus symmetrisch zu befüllen
        sort!(verts_in_b, by = id -> length(get_neighbors(graph, id_to_vertex[id], [:neutral])), rev = true)    
        
        relative_x = BUCKET_XPOS[b]
        
        #Fallunterscheidung für Bucketsize == 1, sonst teilen durch 0 (Bucketsize == 0 wird mit unterer for-Schleife gelöst)
        bucket_size = length(verts_in_b)
        
        if bucket_size == 1
            re_avg_vert_dist = 0
        else
            re_avg_vert_dist = RELATIVE_BUCKET_HEIGHT / (bucket_size - 1)
        end

        re_vert_dist = min(re_avg_vert_dist, MAX_RELATIVE_VERT_DIST)
        #Knotenanzahl gerade, keine Verschiebung (in der Mtte starten), sonst halben Abstand verschieben
        y_start = re_vert_dist * ((bucket_size + 1) % 2) / 2 + BUCKET_Y_OFFSET[b]

        #In diesem Dict stehen ID => Position in canvas
        vert_to_pos = Dict{Int, Tuple{Float64, Float64}}()
        i = 0
        
        for id in verts_in_b    #bei Bucketsize == 0, läuft die Schleie nicht und Dict bleibt leer
            if i % 2 == 0
                vert_to_pos[id] = (relative_x, y_start + re_vert_dist * ((i + 1) ÷ 2)) #diese Rechnung, einfach damit hin und her Logik passt
            else
                vert_to_pos[id] = (relative_x, y_start - re_vert_dist * ((i + 1) ÷ 2))
            end

            i += 1
        end

        return vert_to_pos
    end

    #Dict mit allen Knoten und deren Positionen
    vertices_positions = Dict{Int, Tuple{Float64, Float64}}()

    for bucket in 1:8    
        current_positions  = vert_pos_in_bucket(optimized_vb, bucket)
        vertices_positions = merge(vertices_positions, current_positions)
    end
        
 #Berechnung der Kantenpositionen
    #Dict mit allen Kanten und deren Start- u. Endpositionen. Letztes Element des äußeren
    #Tupels ist Kontrollpunkt, wenn die Kante gebigen werden muss. Überprüfung auf nötiges
    #biegen nur innerhalb eines Buckets.
    edges_positions = Dict{Int, Tuple{Float64, Float64, Float64, Float64, Union{Tuple{Float64, Float64}, Nothing}}}()
    i = 0
    for edge in graph.edges
        id = edge.id
        v_start_id = edge.u.id
        v_end_id = edge.v.id

        #Aktuell wie bei Knoten nur relative Positionen
        x_start, y_start = vertices_positions[v_start_id]
        x_end, y_end     = vertices_positions[v_end_id]

        #Test, ob Kante parallel zu Buckt ist und Knoten schneidet.
        ctrl_point = nothing 
        
        if x_start == x_end
            v_in_bucket = [pos for (id, pos) in vertices_positions if pos[1] == x_start
                           && id != v_start_id && id != v_end_id]
            
            for pos in v_in_bucket
                if dist_point_edge(pos[1], pos[2], x_start, y_start, x_end, y_end) == 1   
                    sign = (i % 2 == 0 ? 1 : -1)
                    ctrl_point = x_start + sign * CURVE_X_OFFSET_FACTOR * abs(y_start - y_end), (y_start + y_end) / 2
                    break
                end
            end
        end

        i += 1

        edges_positions[id] = (x_start, y_start, x_end, y_end, ctrl_point)
    end
    
    return vertices_positions, edges_positions
end

function absolut_edge_pos(w::Int32, h::Int32, pos::Tuple{Float64, Float64, Float64, Float64})::Tuple{Float64, Float64, Float64, Float64}
    x1, y1, x2, y2 = pos    #relativ
    v_centr = h/2

    #Berechnung absoluter Position analog zu absoluter Knotenposition
    real_x1, real_y1 = w * x1, v_centr + h * y1 
    real_x2, real_y2 = w * x2, v_centr + h * y2 

    r1 = Float64((is_big_vert(x1) ? BIG_VERTEX_R : SMALL_VERTEX_R))    #checkt, ob Knoten big oder small vertex ist und setzt Radius entsprechend
    r2 = Float64((is_big_vert(x2) ? BIG_VERTEX_R : SMALL_VERTEX_R))
        
    start_p, end_p = fix_egde_ends(real_x1, real_y1, r1, real_x2, real_y2, r2)
    
    return start_p[1], start_p[2], end_p[1], end_p[2]
end

"""
    draw_gamegraph

Funktion bekommt Dict mit relativen Höhen der Objekten und Breite/ Höhe des widgets. 
Damit werden erst erst absoluten Positionen berechnet. Soll nämlich innerhalb des Callbacks
ausgeführt werden, "construct_gamegraph" außerhalb. Deswegen Trennung relativer und
absoluter Positionsberechnung.
"""
#Bekommt Breite und Höhe des Widgets mit zum Skalieren
function draw_gamegraph(ctx, w::Int32, h::Int32,                    #Int32 verwendet, da widget Int32 zurück gibt
                        v_pos::Dict{Int, Tuple{Float64, Float64}},  #Knoten
                        e_pos::Dict{Int, Tuple{Float64, Float64, Float64, Float64, Union{Tuple{Float64, Float64}, Nothing}}}, #Kanten
                        state::GameState
                        )  
    graph = state.graph
  #Knoten zeichnen       
    id_to_vertex = Dict(v.id => v for v in graph.vertices)
  
    for (id, pos) in v_pos 
        vertex = id_to_vertex[id]
        
        #Knoten die mit keiner Kante mehr verbunden sind (alle gecuttet) werden für Optik nicht mehr angezeigt.
        #Außer s und t, dann aber gameover-screen.
        (id == graph.s.id || id == graph.t.id) || (length(get_neighbors(graph, vertex, [:neutral, :short])) == 0) && continue
        
        relative_x, relative_y = pos
        v_centr    = h/2    #vertikale Mitte des widgets
        
        #Berechnung absoluter Positionen mit w (widget width) und h (widget height)
        real_x = w * relative_x
        real_y = v_centr + h * relative_y

        if is_s(relative_x)       #s ist durch relativen x-Wert eindeutig bestimmt 
            draw_big_vertex(ctx, real_x, real_y, "s")     
        elseif is_t(relative_x)    #t analog eindeutig bestimmt
            draw_big_vertex(ctx, real_x, real_y, "t")
        else
            draw_small_vertex(ctx, real_x, real_y)
        end

        draw_weight_box(ctx, real_x, real_y, Float64(id))
    end

  #Kanten und ggf. Gewichte zeichnen
    #Um ID auf Kante zurückzuführen, für state/ weight. Das zweite Dict, um badges nach allen Kanten zu zeichnen (sonst überdeckt)
    id_to_edge = Dict(e.id => e for e in graph.edges) 
    visible_edges_pos = Dict{Int, Tuple{Float64, Float64, Float64, Float64, Union{Tuple{Float64, Float64}, Nothing}}}()
    
    for (id, pos_and_ctrl) in e_pos  
        x1, y1, x2, y2, ctrl_point = pos_and_ctrl
        pos = x1, y1, x2, y2

        start_x, start_y, end_x, end_y = absolut_edge_pos(w, h, pos)

        #Zustandsüberprüfung (bei state == :cut, Kante weglassen im canvas)
        edge = id_to_edge[id]

        if edge.state == :neutral
            if ctrl_point === nothing
                draw_neutral_edge(ctx, start_x, start_y, end_x, end_y)
            else
                v_centr = h/2
                ctrl_x, ctrl_y = w * ctrl_point[1], h/2 + h * ctrl_point[2]
                draw_neutral_curved_edge(ctx, start_x, start_y, end_x, end_y, ctrl_x, ctrl_y)
            end   
        elseif edge.state == :short
            if ctrl_point === nothing
                draw_short_edge(ctx, start_x, start_y, end_x, end_y)
            else
                v_centr = h/2
                ctrl_x, ctrl_y = w * ctrl_point[1], h/2 + h * ctrl_point[2]
                draw_short_curved_edge(ctx, start_x, start_y, end_x, end_y, ctrl_x, ctrl_y)
            end
        end

        if edge.state != :cut
            visible_edges_pos[id] = start_x, start_y, end_x, end_y, ctrl_point
        end
    end
        
    #weight-badge zeichnen, falls weighted
    for (id, coords) in visible_edges_pos
        edge = id_to_edge[id]
        
        if edge.weight != 0
            x1, y1, x2, y2, ctrl_point = coords

            if ctrl_point === nothing 
                edge_mid_x = (x1 + x2) / 2 
                edge_mid_y = (y1 + y2) / 2
            else
                ctrl_x = ctrl_point[1] * w
                
                edge_mid_x = (x1 + ctrl_x) / 2  #Kontrollpunkt zieht Kurve irgednwie in die Mitte der x-Werte
                edge_mid_y = (y1 + y2) / 2
            end

        draw_weight_box(ctx, edge_mid_x, edge_mid_y, edge.weight)
        end
    end

  #Gameover-Screen mit Überprüfung
    if state.winner !== nothing
        set_source_rgba(ctx, 0.0, 0.0, 0.0, 0.40)
        paint(ctx)
        text = status_string(state)
        set_source_rgb(ctx, 1.0, 1.0, 1.0)
        set_font_size(ctx, 100.0)
        te = text_extents(ctx, text)
        move_to(ctx, w / 2 - te[3] / 2 - te[1],
                     h / 2 - te[4] / 2 - te[2])
        show_text(ctx, text)
    end
end

"""
    dist_point_edge

Berechnet Abstand vom angeklickten Punkt auf dem Canvas und einer Kante.
So kann die nächstgelegenste gefunden und damit der Zug bestimmt werden.
"""
function dist_point_edge(p_1::Float64, p_2::Float64, e_x1::Float64, e_y1::Float64, e_x2::Float64, e_y2::Float64)::Float64
    P = [p_1, p_2]
    A = [e_x1, e_y1]
    B = [e_x2, e_y2]
    v = B - A       #Richtungsvektor der Geraden (Strahl eig)
    
    t = dot(P - A, v) / dot(v, v)   #dot ist Skalarprodukt

    if t < 0    #t muss zwischen 0 und 1 liegen, um auf der Kante zu sein.
        return norm(A - P)
    elseif t > 1
        return norm(B - P)
    else
        return norm(A + t * v - P)
    end
end

"""
Berechnet Abstand von Klick zu Kante. Wenn Kante curved ist Sonderfall,
Aufteilung in zwei Geraden (muss reichen).
"""
function dist_click_edge(x::Float64, y::Float64, w::Int32, h::Int32, pos_and_ctrl)::Float64
    x1, y1, x2, y2, ctrl_point = pos_and_ctrl
    x1, y1, x2, y2 = absolut_edge_pos(w, h, (x1, y1, x2, y2))

    if ctrl_point === nothing
        return dist_point_edge(x, y, x1, y1, x2, y2)
    else
        ctrl_x, ctrl_y = w * ctrl_point[1], h/2 + h * ctrl_point[2]
        
        dist_1 = dist_point_edge(x, y, x1, y1, ctrl_x, ctrl_y)
        dist_2 = dist_point_edge(x, y, x2, y2, ctrl_x, ctrl_y)
        
        return min(dist_1, dist_2)
    end
end

function run_game(state::GameState = new_game(random_graph(15, 40, weighted=false)))
    state_obs = Observable(state)
    win          = GtkWindow("Shannon_Switching_Game", FIELD_WIDTH, FIELD_HEIGHT + 110)
    vbox         = GtkBox(:v)
    hbox         = GtkBox(:h)
    btn          = GtkButton("New Game")
    weight_label = GtkLabel("Weight: 0")
    ai_short     = GtkCheckButton("Computer Short")
    ai_cut       = GtkCheckButton("Computer Cut")
    status_label = GtkLabel("Short's turn")
    canvas       = GtkCanvas(FIELD_WIDTH, FIELD_HEIGHT)

    Gtk4.G_.set_hexpand(canvas, true)
    Gtk4.G_.set_vexpand(canvas, true)

    Gtk4.G_.set_margin_top(hbox, 6)
    Gtk4.G_.set_margin_bottom(hbox, 6)
    Gtk4.G_.set_margin_start(hbox, 10)
    Gtk4.G_.set_margin_end(hbox, 10)
    Gtk4.G_.set_spacing(hbox, 25)

    push!(win, vbox)
    push!(vbox, hbox)
    push!(hbox, btn)
    push!(hbox, weight_label)
    push!(hbox, ai_short)
    push!(hbox, ai_cut)
    push!(hbox, status_label)
    push!(vbox, canvas)

    layout_obs = Observable(construct_gamegraph(state.graph)) #außerhalb draw Callbacks, da Positionen fest bleiben

    @guarded draw(canvas) do widget
        state = state_obs[]
        ctx = getgc(widget)
        
        w = Gtk4.G_.get_width(widget)
        h = Gtk4.G_.get_height(widget)
        state        = state_obs[]
        verts, edges = layout_obs[]

        set_source_rgb(ctx, 1.0, 1.0, 1.0)   #Canvas löschen, bevor neu gezeichnet wird (sonst weiterhin gecuttete edges sichtbar)
        paint(ctx)
        
        draw_gamegraph(ctx, w, h, verts, edges, state)
    end

    on(state_obs) do state
        Gtk4.G_.set_label(status_label, status_string(state))
        Gtk4.G_.set_label(weight_label, weight_string(state))
        draw(canvas)
    end

    function maybe_ai_move()
        @idle_add begin
            s = state_obs[]

            !isnothing(s.winner) && return false
            s.current_player != :short && return false
            Gtk4.G_.get_active(ai_short) || return false

            edge = short_strategy(s)
            make_move!(s, edge)
            notify(state_obs)

            return false
        end
    end

    click = GtkGestureClick()
    push!(canvas, click)

    signal_connect(click, "pressed") do _ctrl, _n_press, x, y
        x, y   = Float64(x), Float64(y)   #damit zur Sicherheit typisiert ist für "dist_point_edge()"s
        state  = state_obs[]
        verts, edges = layout_obs[]
        state.winner !== nothing && return
        
        #Klicks ignorieren, wenn Computer dran ist
        ai_active = state.current_player == :short ? Gtk4.G_.get_active(ai_short) :
                                                     Gtk4.G_.get_active(ai_cut)
        ai_active && return
        
        #nächstgelegenste Kante identifzieren
        w = Gtk4.G_.get_width(canvas)
        h = Gtk4.G_.get_height(canvas)

        visible_edges = [e.id for e in state.graph.edges if e.state != :cut]
        sort!(visible_edges, by = id -> dist_click_edge(x, y, w, h, edges[id]))

        id_to_edge = Dict(e.id => e for e in state.graph.edges)
        nearest_edge_id = visible_edges[1]
        nearest_edge    = id_to_edge[nearest_edge_id]
        nearest_edge.state != :neutral && return  #klick ignorieren
        
        #Prüfen, ob Klick nah genug an Kante war, falls nicht ignorieren.
        distance = dist_click_edge(x, y, w, h, edges[nearest_edge_id])
        distance > CLICK_TOLERANCE && return
        make_move!(state, nearest_edge)
        notify(state_obs)
        maybe_ai_move() 
    end

    #Reset button
    signal_connect(btn, "clicked") do _
        new_graph    = random_graph(15, 40, weighted=false)
        layout_obs[] = construct_gamegraph(new_graph)
        state_obs[]  = new_game(new_graph)
        maybe_ai_move()
    end
    
    signal_connect(ai_short, "toggled") do _
        maybe_ai_move()
    end

    show(win)
    Gtk4.start_main_loop()
    # Need to block the main thread until the window is closed.
    if !isinteractive()
        done = Channel{Nothing}(1)
        signal_connect(win, "close-request") do _
            isopen(done) && put!(done, nothing)
            return false
        end
        take!(done)
    end
end