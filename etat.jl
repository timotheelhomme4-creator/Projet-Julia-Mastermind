export EtatPartie, nouvelle_partie

mutable struct EtatPartie
    code_secret::Vector{Symbol}
    propositions::Vector{Vector{Symbol}}
    resultats::Vector{Tuple{Int, Int}}
    terminee::Bool
end

"""
Fonction permettant de définir le struct EtatPartie pour qu'il corresponde à une partie neuve : 
    code secret = code secret
    proposition = aucune proposition
    resultats = aucun resultat car aucune proposition
    partie non terminée
"""
function nouvelle_partie(code_secret)
    EtatPartie(code_secret,[],[],false)
end

"""
Fonction qui met à jour l'état de la partie en y injectant (dans EtatPartie) la proposition du joueur et le résultat et, si le joueur n'a plus d'essais, met fin à la partie
"""
function enregistrer_coup(etat::EtatPartie, proposition, code)
    (bien, mal) = verifier_proposition(code, proposition)
    push!(etat.propositions, proposition)
    push!(etat.resultats, (bien, mal))
    if bien == length(code) || length(etat.propositions) >= MAX_ESSAIS
        etat.terminee = true
    end
    return etat
end
