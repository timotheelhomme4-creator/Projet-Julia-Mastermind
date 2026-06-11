export generer_code_secret, verifier_proposition, generer_code_partie, lire_proposition, afficher_resultat

using Random
using .Main.Mastermind: Difficulte

"""
Génère une seed de 10 caractères aléatoires parmi majuscules, minuscules et chiffres
    exemple de seed return : "Ah6gt9khd7"
"""
function generer_code_partie()
    chars = collect("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
    return String(rand(chars, 10))
end

"""
Transforme la seed en code couleur

Cette fonction change chaque string de la seed en sa valeur numérique ASCII
Ensuite, il la divise par le nombre de couleur de la partie et prend le reste (∈ [0,n-1]) et fait + 1 (pour ∈ [1,n])
De là, on peut forcément lier cette lettre à une couleur que l'on pousse dans le vecteur solution
"""
function decoder_code_en_solution(seed::String, config::Difficulte)
    n= length(config.couleurs)
    solution = Symbol[]
    for i in 1:config.longueur_code
        idx = Int(seed[i]) % n + 1      #idx ∈ [1,n]
        push!(solution, config.couleurs[idx])
    end
    return solution
end

"""
Cette fonction génère un code secret en fonction de si la seed est fournie, enregistrée ou équivaut à nothing
"""
function generer_code_secret(config::Difficulte, seed::Union{String,Nothing} = nothing)
    #cas 1 : une seed est fournie
    if seed !== nothing
        seed_maj   = uppercase(seed)
        seed_etendu = seed_maj ^ (div(10, length(seed_maj)) + 1)   #exemple : "ABC" → "ABCABCABCABC..."
        code_partie = seed_etendu[1:10]
    #cas 2 : une seed est déjà enregistrée
    elseif hasproperty(config, :code_partie) && config.code_partie !== nothing
        code_partie = config.code_partie
    #cas 3 : pas de seed
    else
        code_partie = generer_code_partie()
    end
    solution = decoder_code_en_solution(code_partie, config)
    return (solution, code_partie)
end

"""
compare le code secret et les propositions de l'utilisateurs et renvoie le nombre de bille bien placées et de billes mal placées
"""
function verifier_proposition(code_secret, proposition)
    bien_places = 0
    mal_places = 0

    # Listes restantes après retrait des bien placés
    reste_code = Symbol[]
    reste_prop = Symbol[]

    # Étape 1 : compter les bien placés
    for i in eachindex(code_secret)
        if code_secret[i] == proposition[i]
            bien_places += 1
        else
            push!(reste_code, code_secret[i])
            push!(reste_prop, proposition[i])
        end
    end

    # Étape 2 : compter les mal placés
    for c in reste_prop
        if c in reste_code
            mal_places += 1
            deleteat!(reste_code, findfirst(==(c), reste_code))
        end
    end

    return (bien_places, mal_places)
end

"""
Cette fonction transforme la proposition soumise (sous forme de ["R","V",...]) en vecteur de symbols [:R,:V,...]
"""
function lire_proposition(entree::Vector{<:AbstractString})
    return Symbol.(uppercase.(entree))
end

