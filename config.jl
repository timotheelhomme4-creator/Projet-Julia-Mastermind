export Difficulte, obtenir_difficulte

mutable struct Difficulte
    longueur_code::Int
    nombre_essais::Int
    couleurs::Vector{Symbol}
    code_partie::Union{String, Nothing}  # ← nouveau : le code saisi ou généré
end

"""
Fonction permettant de définir le struct Difficulte en fonction du niveau de difficulté choisi
"""
function obtenir_difficulte(niveau::Symbol,code_partie::Union{String, Nothing} = nothing)
    if niveau == :facile
        return Difficulte(3, 9, [:R, :V, :B, :J, :M, :O], code_partie)
    elseif niveau == :normal
        return Difficulte(4, 10, [:R, :V, :B, :J, :M, :O], code_partie)
    elseif niveau == :difficile
        return Difficulte(5, 11, [:R, :V, :B, :J, :M, :O], code_partie)
    end
end