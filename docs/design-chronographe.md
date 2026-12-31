# Design « Chronographe »

L'interface de Steps s'inspire d'un cadran de chronographe sombre : fond graphite mat, lisibilité immédiate des chiffres et deux anneaux concentriques pour distinguer l'objectif du jour du palier doré. Le code de référence de la palette se trouve dans `Shared/Domain/ChronoColorScale.swift`.

## Palette

Les fonds et les textes restent neutres afin que la couleur serve uniquement à lire la progression et l'état de la journée.

| Rôle | Valeur | Usage |
| --- | --- | --- |
| Fond principal | `#111113` | Arrière-plan des écrans et du cadran |
| Surface | `#18181B` | Cartes et modules de statistiques |
| Surface surélevée | `#1F1F23` | Contrôles secondaires et zones actives |
| Fond de cadran | `#151518` | Puits du cadran 12 index dans le widget moyen |
| Fond de cadran profond | `#0B0B0D` | Puits du cadran dans le petit widget |
| Filet | Blanc à 8 % | Séparations fines entre blocs et bordure neutre des widgets |
| Texte principal | `#F5F5F7` | Compteur de pas en cours, titres et totaux |
| Texte secondaire | `#9A9AA1` | Légendes, unités et comparaisons |
| Texte tertiaire | `#636369` | Graduations discrètes et états inactifs |
| Or clair | `#F2D272` | Point fort du dégradé de l'anneau bonus |
| Or moyen | `#C89B2B` | Départ du dégradé doré |
| Or foncé | `#B8871B` | Fin du dégradé doré |
| Accent or | `#E8C55A` | `AccentColor` global de l'application, repère 12 h et compteur au palier doré |
| Violet joker | `#9B72F2` | Marqueur et anneau des jours sauvés au joker dans le calendrier Statistiques |
| Violet joker doux | `#7C52D6` | Liaison de série associée aux jours sauvés au joker |

Dans toute l'application, le violet est réservé exclusivement aux jours sauvés au joker dans le calendrier Statistiques.

## Échelle de progression

L'anneau principal passe continûment du rouge au vert en faisant varier la teinte HSL (saturation `0.78`, luminosité `0.49`) selon le ratio `pas / objectifQuotidien`, borné entre `0` et `1` :

- De `0 %` à `55 %` : glissement de `6°` (`#DE2F1B`) vers `38°` (`#DE971B`).
- De `55 %` à `100 %` : glissement de `38°` (`#DE971B`) vers `145°` (`#1BDE6D`).

Au-delà de 100 % de l'objectif principal, un second anneau doré prend le relais jusqu'à l'objectif Gold (`#C89B2B` vers `#F2D272`, puis `#B8871B`). Le même code couleur s'applique dans l'écran principal, dans les widgets et dans les barres de la vue hebdomadaire pour garder un repère identique d'un écran à l'autre.

## Liaisons du calendrier Statistiques

Dans le calendrier mensuel de l'onglet Statistiques, le trait qui relie deux jours consécutifs change selon le type de série. Une liaison de série normale est tracée en émeraude entre deux jours valides, et en violet doux (`#7C52D6`) lorsqu'un jour sauvé au joker intervient. Une liaison de série dorée utilise le dégradé doré `goldGradient` avec un halo doré léger, uniquement entre deux jours consécutifs ayant atteint le palier doré.

## Typographie et lecture des chiffres

Le compteur de pas utilise les chiffres tabulaires pour éviter que le nombre ne tremble pendant la marche lors des mises à jour `CMPedometer`. La fonction `ChronoColorScale.formatSteps` insère une espace ASCII entre les milliers afin que l'affichage reste identique quels que soient les réglages régionaux iOS et les tests unitaires.

Les titres et libellés suivent la casse de phrase habituelle en français. L'écran laisse l'anneau et le total du jour dominer le champ visuel ; les informations secondaires (distance, étages, moyenne de la semaine, série en cours) restent en retrait grâce au texte secondaire `#9A9AA1`.

## Compteur de pas et cadrans des widgets

Le nombre de pas change de couleur selon le palier atteint via `ChronoColorScale.stepCountColor(for:)` : `#F5F5F7` en cours de journée, `#1BDE6D` dès l'objectif principal atteint, puis `#E8C55A` dès le palier doré. Cette teinte s'applique aux cadrans, aux fiches de détail des onglets Semaine et Statistiques et aux widgets (compteur principal et pourcentage affiché au centre du cadran).

Le centre du cadran reste épuré, sans libellé `GOLD` en capitales au-dessus du compteur. Sur le widget moyen (« Registre horloger »), un cadran encastré sur le fond `#151518` porte 12 index horaires autour du pourcentage centré. Le petit widget repose sur le fond plus profond `#0B0B0D` avec des marges réduites.

Les widgets adoptent une bordure neutre en filet (blanc à 8 %), sans contour coloré, et n'indiquent jamais le nombre de pas restants. Dans le widget moyen, des sous-registres séparés par des filets fins présentent la série en cours (`Série` ou `Série dorée`) lorsqu'elle est active, ainsi que la moyenne hebdomadaire.

## Icône de l'application

Le fichier `StepsApp/Assets.xcassets/AppIcon.appiconset/AppIcon.png` est un PNG RGB opaque de 1024 × 1024 pixels sans canal alpha (requis par iOS). Le dessin reprend le cadran :

- Fond graphite `#111113` légèrement satiné vers le centre.
- Couronne extérieure de 60 graduations radiales (48 fines, 11 majeures plus claires, et un double repère or `#E8C55A` à midi).
- Arc principal vert émeraude `#22C55E` couvrant environ 87 % du tour avec extrémités arrondies, posé dans une rainure sombre.
- Anneau concentrique intérieur en or brossé reprenant les tons `#C89B2B`, `#F2D272` et `#B8871B`.
- Centre épuré avec un filet discret et un point de pivot doré.

Les marges placent les graduations à l'intérieur d'un rayon de 441 px sur 512 px pour éviter toute coupe par le masque arrondi d'iOS.
