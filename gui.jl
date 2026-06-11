module GUI_Makie

using GLMakie
using LinearAlgebra
using ..Mastermind

export lancer_interface


# Conversion symbole → couleur RGB
#-------------------------------------
"""
Associe une couleur à un symbole.
Si le symbole est inconnu, la couleur par défaut est un gris. 
"""
function couleur_symbole(sym::Symbol)
    if sym == :R;       return RGBf(1, 0, 0)
    elseif sym == :V;   return RGBf(0, 0.7, 0)
    elseif sym == :B;   return RGBf(0, 0, 1)
    elseif sym == :J;   return RGBf(1, 1, 0)
    elseif sym == :M;   return RGBf(1, 0, 1)
    elseif sym == :O;   return RGBf(1, 0.65, 0)
    else;               return RGBf(0.7, 0.7, 0.7)
    end
end


#   Interface principale
#-------------------------------------
"""
Fonction qui fait, grâce à l'agencement de multiples fonctions, apparaître l'interface Makie où va apparraître le jeu.
    Difficulté par défaut : normale
    Seed par défaut : aucune => hasard
"""
function lancer_interface(niveau::Symbol = :normal, seed_externe::Union{String,Nothing} = nothing)

    config = obtenir_difficulte(niveau)
    (code_secret, code_partie) = generer_code_secret(config, seed_externe)
    code_affiche = seed_externe !== nothing ? seed_externe : code_partie

    couleur_selectionnee = Ref{Union{Symbol,Nothing}}(nothing)
    ligne_active         = Ref(1)
    partie_terminee      = Ref(false)
    ligne_complete       = Ref(false)
    mode_clavier         = Ref(false)
    pos_clavier_coul     = Ref(1)
    pos_clavier_col      = Ref(1)
    vient_de_completer   = Ref(false)
    nums_visible         = Ref(true)

    plateau = Matrix{Union{Symbol,Nothing}}(undef, config.nombre_essais, config.longueur_code)
    fill!(plateau, nothing)

    trous_nums = Observable(fill("", config.nombre_essais * config.longueur_code))
    palette_nums     = Makie.AbstractPlot[]

    seed_confirmee = Ref{Union{String,Nothing}}(seed_externe)

    hist_plateau  = Vector{Matrix{Union{Symbol,Nothing}}}()
    hist_feedback = Vector{Vector{RGBf}}()
    hist_ligne    = Vector{Int}()

    redo_plateau  = Vector{Matrix{Union{Symbol,Nothing}}}()
    redo_feedback = Vector{Vector{RGBf}}()
    redo_ligne    = Vector{Int}()

    menu_pret = Ref(false)


    #           Figure
    #-------------------------------------

    fig = Figure(size = (1200, 760))

    toolbar = fig[1, 1] = GridLayout()

    menu_type = Menu(
        toolbar[1, 1],
        options = ["Facile", "Normal", "Difficile"],
        default = uppercasefirst(String(niveau)),
        width   = 110
    )

    Label(toolbar[1, 2], "Seed (↵) :", halign = :right, tellwidth = true)
    tb_seed = Textbox(toolbar[1, 3],
        placeholder = seed_externe !== nothing ? seed_externe : "optionnel + ↵",
        width = 160)

    btn_new     = Button(toolbar[1, 4], label = "New game")
    btn_restart = Button(toolbar[1, 5], label = "Restart game")
    btn_undo    = Button(toolbar[1, 6], label = "Undo move")
    btn_redo    = Button(toolbar[1, 7], label = "Redo move")
    btn_solve   = Button(toolbar[1, 8], label = "Solve game")
    menu_bot = Menu(toolbar[1, 9],
    options = ["Bot off", "Stratégie", "Instantané"],
    default = "Bot off",
    width   = 120)
    btn_bot_launch = Button(toolbar[1, 10], label = "▶ Lancer")
    
    Label(fig[2, 1], "GUESS",
          fontsize = 32, halign = :center, tellheight = true)

    label_code = Label(fig[3, 1],
        "Code de partie : $code_affiche",
        fontsize = 13, halign = :center,
        color = :gray, tellheight = true)

    label_status = Label(fig[4, 1], "",
        fontsize = 22, halign = :center,
        color = :red, tellwidth = false, tellheight = false)

    label_mode = Label(fig[5, 1], "",
        fontsize = 13, halign = :center,
        color = RGBf(0.2, 0.2, 0.8), tellheight = true)

    gl = fig[6, 1] = GridLayout()
    rowsize!(fig.layout, 4, Fixed(30))   # label_status — hauteur fixe 30px
    rowsize!(fig.layout, 5, Fixed(20))   # label_mode   — hauteur fixe 20px

    ax_palette  = Axis(gl[1, 1])
    ax_plateau  = Axis(gl[1, 2])
    ax_feedback = Axis(gl[1, 3])

    colsize!(gl, 1, Relative(0.15))
    colsize!(gl, 2, Relative(0.65))
    colsize!(gl, 3, Relative(0.20))

    for ax in (ax_palette, ax_plateau, ax_feedback)
        hidespines!(ax)
        hidedecorations!(ax)
        Makie.deactivate_interaction!(ax, :scrollzoom)
        Makie.deactivate_interaction!(ax, :rectanglezoom)
    end


    #         Palette
    #-------------------------------------
    xlims!(ax_palette, -1, 1)
    ylims!(ax_palette, 0, config.nombre_essais + 1)

    palette_positions = Dict{Symbol, Point2f}()
    centre = config.nombre_essais / 2
    n      = length(config.couleurs)

    for (i, c) in enumerate(config.couleurs)
        y = centre + (n / 2) - i + 0.5
        palette_positions[c] = Point2f(0, y)
        scatter!(ax_palette, 0, y, markersize = 32, color = couleur_symbole(c))
        push!(palette_nums, text!(ax_palette, 0, y, text = string(i), align = (:center, :center), fontsize = 14, color = :black))
    end


    # Indicateur de couleur active en mode clavier (triangle à gauche)
    #---------------------------------------------------------------------
    barre_palette_y     = Observable(Float32[-0.6])
    barre_palette_color = Observable(RGBAf[RGBAf(0, 0, 0, 0)])
    scatter!(ax_palette, fill(-0.6f0, 1), barre_palette_y, 
            marker     = :rtriangle,
             markersize = 12,
             color      = barre_palette_color
    )
    
    #            Plateau
    #-------------------------------------
    xlims!(ax_plateau, 0, config.longueur_code + 1)
    ylims!(ax_plateau, -1, config.nombre_essais + 1)

    trous_x        = Float32[]
    trous_y        = Float32[]
    couleurs_trous = Observable(RGBf[])

    for l in 1:config.nombre_essais, c in 1:config.longueur_code
        push!(trous_x, Float32(c))
        push!(trous_y, Float32(config.nombre_essais - l + 1))
        push!(couleurs_trous[], RGBf(0.85, 0.85, 0.85))
    end
    scatter!(ax_plateau, trous_x, trous_y, color = couleurs_trous, markersize = 26)
    plateau_nums_plot = text!(ax_plateau, trous_x, trous_y, text = trous_nums, align = (:center, :center), fontsize = 11, color = :black)


    # Indicateur de colonne active en mode clavier (contour)
    #--------------------------------------------------------
    selection_x      = Observable(Float32[1.0])
    selection_y      = Observable(Float32[Float32(config.nombre_essais)])
    selection_stroke = Observable(RGBAf(0.0, 0.0, 0.0, 0.0))
    scatter!(ax_plateau, selection_x, selection_y,
             color       = RGBAf(0, 0, 0, 0),
             markersize  = 30,
             strokecolor = selection_stroke,
             strokewidth = 2.5)

    secret_x      = Float32[Float32(i) for i in 1:config.longueur_code]
    secret_y      = fill(0.0f0, config.longueur_code)
    secret_colors = Observable(fill(RGBf(0.5, 0.5, 0.5), config.longueur_code))
    scatter!(ax_plateau, secret_x, secret_y, color = secret_colors, markersize = 26)


    #            Feedback
    #-------------------------------------
    dx        = 0.25
    y_spacing = 0.98
    xlims!(ax_feedback, 0, dx * (config.longueur_code + 1))
    ylims!(ax_feedback, 0, config.nombre_essais + 1)

    feedback_x      = Float32[]
    feedback_y      = Float32[]
    feedback_colors = Observable(RGBf[])

    for ligne in 1:config.nombre_essais
        y = (config.nombre_essais - ligne + 1.5) * y_spacing
        for i in 1:config.longueur_code
            push!(feedback_x, Float32(i * dx))
            push!(feedback_y, Float32(y))
            push!(feedback_colors[], RGBf(0.7, 0.7, 0.7))
        end
    end

    scatter!(ax_feedback, feedback_x, feedback_y,
             color       = feedback_colors,
             markersize  = 10,
             strokewidth = 1.5,
             strokecolor = :black
    )
    # Info pour activer le mode flèche clavier
    #----------------------------------------------

    Label(fig[7, 1], "Pour activerle mode clavier, cliquez sur ','",
        fontsize = 16, halign = :center, tellheight = true)

    #        Fonctions internes 
    #---------------------------------------------
    
    # Fonction qui vérifie une à une si les case d'une lignes sont vides et retourne vrai ou faux si la ligne est complète ou non
    
    function ligne_est_complete(l::Int)
        return !any(plateau[l, :] .=== nothing)
    end

    
    # Fonction qui colore la ligne de feedback en vert (pour indiquer que la ligne est complète)

    function allumer_feedback_vert(l::Int)
        start = (l - 1) * config.longueur_code
        for i in 1:config.longueur_code
            feedback_colors[][start + i] = RGBf(0, 0.75, 0)
        end
        notify(feedback_colors)
    end

    
    # Fonction qui remet la ligne de feedback en gris
    
    function eteindre_feedback(l::Int)
        start = (l - 1) * config.longueur_code
        for i in 1:config.longueur_code
            feedback_colors[][start + i] = RGBf(0.7, 0.7, 0.7)
        end
        notify(feedback_colors)
    end

    
    # Affiche le code secret 
    
    function reveler_code()
        for i in 1:config.longueur_code
            secret_colors[][i] = couleur_symbole(code_secret[i])
        end
        notify(secret_colors)
    end

    
    # Sauvegarde les données du plateau dans un historique et efface le redo
    
    function sauvegarder_etat()
        push!(hist_plateau,  copy(plateau))
        push!(hist_feedback, copy(feedback_colors[]))
        push!(hist_ligne,    ligne_active[])
        empty!(redo_plateau); empty!(redo_feedback); empty!(redo_ligne)
    end

    
    # Sauvergarde l'état actuel du jeu pour permettre le redo
    #    -copie le plateau
    #    -rénitialise le redo  
    
    function appliquer_etat(p, fb, la)
        copy!(plateau, p)
        feedback_colors[] = copy(fb)
        notify(feedback_colors)
        ligne_active[] = la
        for l in 1:config.nombre_essais, c in 1:config.longueur_code
            idx = (l - 1) * config.longueur_code + c
            couleurs_trous[][idx] = plateau[l, c] === nothing ?
                RGBf(0.85, 0.85, 0.85) : couleur_symbole(plateau[l, c])
        end
        notify(couleurs_trous)
        trous_nums[] = [plateau[l,c] === nothing ? "" : string(findfirst(==(plateau[l,c]), config.couleurs)) for l in 1:config.nombre_essais for c in 1:config.longueur_code]; notify(trous_nums)
        secret_colors[] = fill(RGBf(0.5, 0.5, 0.5), config.longueur_code)
        notify(secret_colors)
        label_status.text[] = ""
        partie_terminee[]    = false
        vient_de_completer[] = false
        ligne_complete[]     = ligne_est_complete(la)
        if ligne_complete[]
            allumer_feedback_vert(la)
        end
    end

    
    # Rénitialise complètement la partie : le plateau, les feedbacks et les historiques  
    
    function reinitialiser()
        partie_terminee[]    = false
        ligne_complete[]     = false
        vient_de_completer[] = false
        fill!(plateau, nothing)
        couleurs_trous[]  = fill(RGBf(0.85, 0.85, 0.85), config.nombre_essais * config.longueur_code)
        feedback_colors[] = fill(RGBf(0.7,  0.7,  0.7),  config.nombre_essais * config.longueur_code)
        secret_colors[]   = fill(RGBf(0.5,  0.5,  0.5),  config.longueur_code)
        notify(couleurs_trous); notify(feedback_colors); notify(secret_colors)
        trous_nums[] = fill("", config.nombre_essais * config.longueur_code); notify(trous_nums)
        ligne_active[]         = 1
        couleur_selectionnee[] = nothing
        label_status.text[]    = ""
        empty!(hist_plateau);  empty!(hist_feedback);  empty!(hist_ligne)
        empty!(redo_plateau);  empty!(redo_feedback);  empty!(redo_ligne)
    end

    
    # Valide la proposition de la ligne active et met à jour le jeu 
    
    function valider_ligne_active()
        partie_terminee[] && return
        l = ligne_active[]
        ligne_est_complete(l) || return

        sauvegarder_etat()

        prop        = plateau[l, :]
        (bien, mal) = verifier_proposition(code_secret, prop)
        start       = (l - 1) * config.longueur_code

        for i in 1:config.longueur_code
            feedback_colors[][start + i] = RGBf(0.7, 0.7, 0.7)
        end
        for i in 1:bien
            feedback_colors[][start + i] = RGBf(0, 0, 0)
        end
        for i in bien+1:bien+mal
            feedback_colors[][start + i] = RGBf(1, 1, 1)
        end
        notify(feedback_colors)

        ligne_active[]      += 1
        ligne_complete[]     = false
        vient_de_completer[] = false

        if bien == config.longueur_code
            reveler_code()
            label_status.text[] = "Code trouvé en $l essai(s) !"
            partie_terminee[]   = true
            return
        end
        if ligne_active[] > config.nombre_essais
            reveler_code()
            label_status.text[] = "Le code était : $(join(String.(code_secret), " "))"
            partie_terminee[]   = true
        end
    end

    
    # Met à jour les indicateurs visuels de sélection (plateau et palette)

    function maj_selection()
        l = ligne_active[]
        # Indicateur colonne sur le plateau
        selection_x[]    = Float32[Float32(pos_clavier_col[])]
        selection_y[]    = Float32[Float32(config.nombre_essais - l + 1)]
        selection_stroke[] = mode_clavier[] ? RGBAf(0, 0, 0, 1) : RGBAf(0, 0, 0, 0)
        notify(selection_x); notify(selection_y); notify(selection_stroke)
        # Indicateur couleur sur la palette
        p = palette_positions[config.couleurs[pos_clavier_coul[]]]
        barre_palette_y[]    = Float32[p[2]]
        barre_palette_color[] = RGBAf[mode_clavier[] ? RGBAf(0, 0, 0, 1) : RGBAf(0, 0, 0, 0)]
        notify(barre_palette_y); notify(barre_palette_color)
    end

    
    #       Interactions souris
    #-------------------------------------
    on(events(ax_palette).mousebutton) do e
        partie_terminee[] && return
        e.button == Mouse.left && e.action == Mouse.press || return
        pos = mouseposition(ax_palette)
        for (c, p) in palette_positions
            if norm(pos - p) < 0.5
                couleur_selectionnee[] = c
                return
            end
        end
    end

    on(events(ax_plateau).mousebutton) do e
        partie_terminee[] && return
        e.button == Mouse.left && e.action == Mouse.press || return
        couleur_selectionnee[] === nothing && return
        l = ligne_active[]
        l > config.nombre_essais && return
        pos = mouseposition(ax_plateau)
        for c in 1:config.longueur_code
            if norm(pos - Point2f(c, config.nombre_essais - l + 1)) < 0.5
                plateau[l, c] = couleur_selectionnee[]
                idx = (l - 1) * config.longueur_code + c
                couleurs_trous[][idx] = couleur_symbole(couleur_selectionnee[])
                notify(couleurs_trous)
                trous_nums[][idx] = string(findfirst(==(couleur_selectionnee[]), config.couleurs)); notify(trous_nums)
                if ligne_est_complete(l)
                    ligne_complete[]     = true
                    vient_de_completer[] = true
                    allumer_feedback_vert(l)
                else
                    ligne_complete[]     = false
                    vient_de_completer[] = false
                    eteindre_feedback(l)
                end
                return
            end
        end
    end

    on(events(ax_feedback).mousebutton) do e
        partie_terminee[] && return
        e.button == Mouse.left && e.action == Mouse.press || return
        if vient_de_completer[]
            vient_de_completer[] = false
            return
        end
        ligne_complete[] || return
        valider_ligne_active()
    end

    
    #           Clavier
    #----------------------------------
    on(events(fig.scene).keyboardbutton) do e
        e.action in (Keyboard.press, Keyboard.repeat) || return

        if e.key == Keyboard.m && e.action == Keyboard.press
            mode_clavier[] = !mode_clavier[]
            if mode_clavier[]
                label_mode.text[] = "Mode clavier — ↑↓ couleur , <- -> colonne,  Enter-placer, Espace-valider"
                maj_selection()
            else
                label_mode.text[] = ""
                selection_stroke[]    = RGBAf(0, 0, 0, 0)
                barre_palette_color[] = RGBAf[RGBAf(0, 0, 0, 0)]
                notify(selection_stroke); notify(barre_palette_color)
            end
            return
        end
        if e.key == Keyboard.l && e.action == Keyboard.press

            nums_visible[] = !nums_visible[]
            plateau_nums_plot.visible[] = nums_visible[]
                for t in palette_nums
                     t.visible[] = nums_visible[]
                end
            return
        end

        mode_clavier[]    || return
        partie_terminee[] && return

        if e.key == Keyboard.up
            pos_clavier_coul[] = mod1(pos_clavier_coul[] - 1, length(config.couleurs))
            couleur_selectionnee[] = config.couleurs[pos_clavier_coul[]]
            maj_selection()

        elseif e.key == Keyboard.down
            pos_clavier_coul[] = mod1(pos_clavier_coul[] + 1, length(config.couleurs))
            couleur_selectionnee[] = config.couleurs[pos_clavier_coul[]]
            maj_selection()

        elseif e.key == Keyboard.left
            pos_clavier_col[] = mod1(pos_clavier_col[] - 1, config.longueur_code)
            maj_selection()

        elseif e.key == Keyboard.right
            pos_clavier_col[] = mod1(pos_clavier_col[] + 1, config.longueur_code)
            maj_selection()

        elseif e.key == Keyboard.enter
            l = ligne_active[]
            l > config.nombre_essais && return
            c   = pos_clavier_col[]
            col = couleur_selectionnee[]
            col === nothing && return
            plateau[l, c] = col
            idx = (l - 1) * config.longueur_code + c
            couleurs_trous[][idx] = couleur_symbole(col)
            notify(couleurs_trous)
            trous_nums[][idx] = string(findfirst(==(col), config.couleurs)); notify(trous_nums)
        
            if ligne_est_complete(l)
                ligne_complete[]     = true
                vient_de_completer[] = true
                allumer_feedback_vert(l)
            end
            pos_clavier_col[] = mod1(c + 1, config.longueur_code)
            maj_selection()

        elseif e.key == Keyboard.space
            ligne_complete[] || return
            vient_de_completer[] = false
            valider_ligne_active()
        end
    end

    
    #      Seed
    #--------------------
    on(tb_seed.stored_string) do s
        if s === nothing || isempty(strip(String(s)))
            seed_confirmee[] = nothing
        else
            seed_confirmee[] = String(strip(s))
        end
    end

    
    #   Boutons
    #----------------
    on(btn_undo.clicks) do _
        isempty(hist_plateau) && return
        push!(redo_plateau,  copy(plateau))
        push!(redo_feedback, copy(feedback_colors[]))
        push!(redo_ligne,    ligne_active[])
        appliquer_etat(pop!(hist_plateau), pop!(hist_feedback), pop!(hist_ligne))
    end

    on(btn_redo.clicks) do _
        isempty(redo_plateau) && return
        push!(hist_plateau,  copy(plateau))
        push!(hist_feedback, copy(feedback_colors[]))
        push!(hist_ligne,    ligne_active[])
        appliquer_etat(pop!(redo_plateau), pop!(redo_feedback), pop!(redo_ligne))
    end

    on(btn_restart.clicks) do _
        reinitialiser()
        label_code.text[] = "Code de partie : $code_affiche"
    end

    on(btn_new.clicks) do _
        s = tb_seed.stored_string[]
        seed_au_clic = (s === nothing || isempty(strip(String(s)))) ?
                        nothing : String(strip(s))
        lancer_interface(Symbol(lowercase(menu_type.selection[])), seed_au_clic)
    end

    on(btn_solve.clicks) do _
        partie_terminee[]   = true
        reveler_code()
        label_status.text[] = "Solution : $(join(String.(code_secret), "  "))"
    end

    on(btn_bot_launch.clicks) do _
        partie_terminee[] && return
        mode = menu_bot.selection[]
        mode == "Bot off" && return

        moves = mode == "Instantané" ?
            bot_instantane(config, code_secret) :
            calculer_coups_bot(config, code_secret)

        delai = mode == "Instantané" ? 0.05 : 0.35

        @async begin
            for proposition in moves
                partie_terminee[] && break
                l = ligne_active[]
                l > config.nombre_essais && break
                for c in 1:config.longueur_code
                    plateau[l, c] = proposition[c]
                    idx = (l-1)*config.longueur_code + c
                    couleurs_trous[][idx] = couleur_symbole(proposition[c])
                    notify(couleurs_trous)
                    trous_nums[][idx] = string(findfirst(==(proposition[c]), config.couleurs))
                    notify(trous_nums)
                    sleep(delai)
                end
                sleep(delai * 2)
                ligne_complete[] = true
                valider_ligne_active()
                sleep(delai * 3)
            end
        end
    end

    on(menu_type.selection) do sel
        if !menu_pret[]
            menu_pret[] = true
            return
        end
        lancer_interface(Symbol(lowercase(sel)), seed_confirmee[])
    end

    display(fig)
on(events(fig.scene).keyboardbutton) do e
    e.action == Keyboard.press || return
    println("TOUCHE DÉTECTÉE : ", e.key)
end
end

end 