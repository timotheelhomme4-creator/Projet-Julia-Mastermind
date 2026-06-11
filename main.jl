export jouer, jouer_gui

using .Main.Mastermind
using .Main.Mastermind.GUI_Makie


function jouer(niveau::Symbol = :normal)
    # 1. Config
    config = obtenir_difficulte(niveau)

    # 2. Génération du code
    (code, code_partie) = generer_code_secret(config)

    # 3. Initialisation de l'état
    etat = nouvelle_partie(code)

    # 4. Boucle de jeu — main.jl ne fait QUE router les données
    println("Couleurs : ", config.couleurs)

    while !etat.terminee
        print("Proposition : ")
        entree = split(readline())
        proposition = lire_proposition(entree)          # ← délégué à logique.jl

        etat = enregistrer_coup(etat, proposition, code) # ← délégué à etat.jl

        afficher_resultat(etat)                          # ← délégué à logique.jl ou etat.jl
    end
end

function jouer_gui(niveau::Symbol = :normal)
    GUI_Makie.lancer_interface(niveau)
end