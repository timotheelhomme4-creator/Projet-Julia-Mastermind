export calculer_coups_bot, bot_instantane

function calculer_coups_bot(config, code_secret)
    n = config.longueur_code

    # ── Le garde-manger : toutes les recettes possibles ───────
    # On génère tous les codes possibles (ex: 1296 pour n=4, 6 couleurs)
    candidats = vec([collect(p) for p in Iterators.product(
        [config.couleurs for _ in 1:n]...)])

    moves = Vector{Vector{Symbol}}()

    # ── Premier plat fixe ─────────────────────────────────────
    # [R,R,V,B] est le meilleur premier service mathématiquement :
    # il teste 3 couleurs distinctes et des positions variées
    premier_coup = [config.couleurs[1], config.couleurs[1],
                    config.couleurs[2], config.couleurs[3]][1:n]
    prop = premier_coup

    while true
        # ── Servir le plat ────────────────────────────────────
        push!(moves, prop)
        (bien, mal) = verifier_proposition(code_secret, prop)
        bien == n && return moves           # recette trouvée !

        # ── Tamisage : retirer les recettes incompatibles ─────
        # Une recette reste si elle aurait donné le même (bien,mal)
        # face à notre proposition
        candidats = filter(candidats) do c
            verifier_proposition(c, prop) == (bien, mal)
        end

        isempty(candidats) && return moves  # sécurité

        # ── Un seul candidat restant → c'est lui ──────────────
        length(candidats) == 1 && (prop = first(candidats); continue)

        # ── Choisir le prochain plat : celui qui vide le plus ─
        # le garde-manger EN MOYENNE
        meilleur_prop  = first(candidats)
        meilleur_score = Inf

        for c in candidats
            # Simuler toutes les réponses possibles si on joue c
            groupes = Dict{Tuple{Int,Int}, Int}()
            for autre in candidats
                fb = verifier_proposition(autre, c)
                groupes[fb] = get(groupes, fb, 0) + 1
            end

            # Score = moyenne des tailles de groupes
            # (combien de candidats resteraient en moyenne)
            score = sum(values(groupes)^2 for groupes in values(groupes)) / length(candidats)

            if score < meilleur_score
                meilleur_score = score
                meilleur_prop  = c
            end
        end

        prop = meilleur_prop
    end
end

function bot_instantane(config, code_secret)
    return [code_secret]
end