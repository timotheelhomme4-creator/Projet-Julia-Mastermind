module Mastermind

# Installation automatique de GLMakie si absent

using Pkg

if !haskey(Pkg.project().dependencies, "GLMakie")
    println("GLMakie manquant, installation en cours...")
    Pkg.add("GLMakie")
    println("GLMakie installé avec succès.")
end

using GLMakie

# Chargement des modules 
include("jeu/config.jl")    # struct Difficulte, obtenir_difficulte
include("jeu/etat.jl")      # struct EtatPartie, nouvelle_partie
include("jeu/logique.jl")   # generer_code_secret, verifier_proposition
include("ui/gui.jl")        # module GUI_Makie, lancer_interface
include("main.jl")          # fonctions jouer() et jouer_gui()
include("jeu/bot.jl")       # fonctions calculer_coups_bot() et bot_instantane()

# Point d'entrée : appeler Mastermind.lancer()

function lancer(mode::Symbol = :gui, niveau::Symbol = :normal)
    if mode == :gui
        jouer_gui(niveau)
    elseif mode == :terminal
        jouer(niveau)
    else
        println("Mode inconnu : $mode. Utilise :gui ou :terminal")
    end
end
Mastermind.lancer()
end # module
