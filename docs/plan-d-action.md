# Plan d'action — Application Podomètre iOS Personnalisée

## Contexte & Contraintes
- **Plateforme :** iOS (iPhone personnel) — Swift / SwiftUI + WidgetKit.
- **Budget :** 100 % gratuit (sans compte Apple Developer payant).
- **Environnement :** Développement synchronisé sur GitHub depuis Antigravity + compilation/aperçu sur Mac (Xcode) et/ou GitHub Actions.
- **Installation & Renouvellement automatique :** Installation via **SideStore** + automatisation **Raccourcis iOS** pour le renouvellement automatique de la signature tous les 7 jours en Wi-Fi.
- **Source des données :** `CoreMotion` (`CMPedometer`) — capteur direct de l'iPhone (pas de dépendance à HealthKit).

---

## 1. Suivi des pas & Historique
- **Compteur en temps réel** dans l'application ouverte via `CMPedometer.startUpdates`.
- **Sauvegarde locale illimitée** de l'historique quotidien (pour dépasser la limite native de 7 jours de `CMPedometer`).
- **Rattrapage automatique** au lancement de l'app (récupération des jours manqués jusqu'à 7 jours en arrière).
- **Objectif quotidien personnalisable** (ex. 10 000 pas, modifiable à tout moment).
- **Double objectif — Objectif Gold (« Jour doré ») :** un second palier bonus (ex. 15 000 pas) qui s'active une fois l'objectif principal atteint, avec une jauge bonus dorée et un statut spécial « Jour doré » dans l'historique et la semaine.

## 2. Widgets personnalisés (WidgetKit)
- **Cercle de progression** avec **couleur cohérente évolutive** : rouge au démarrage → orange/ambre à mi-parcours → vert à l'approche et à la réussite de l'objectif principal.
- **Jauge bonus dorée** au-delà de 100 % jusqu'à l'objectif Gold (ex. 15 000 pas).
- **Bouton « Actualiser » intégré au widget** (`AppIntent` iOS 17+) permettant de forcer une mise à jour instantanée sans ouvrir l'application.
- **Rafraîchissement automatique** en arrière-plan au rythme optimal autorisé par iOS.
- **Formats prévus :** Petit (carré), Moyen (rectangulaire), et Écran verrouillé.

## 3. Notifications personnalisées
- **Notifications de base pré-configurées** dès l'installation.
- **Gestion personnalisée dans l'app :** possibilité d'ajouter, modifier, activer/désactiver ou supprimer ses propres règles de notification (ex. *« Si moins de 50 % de l'objectif avant 16h → envoyer un rappel »*).
- **Alerte de série en danger :** notification en soirée uniquement si l'objectif quotidien n'est pas encore atteint alors qu'une série est en cours.
- **Notification de félicitations :** déclenchée lorsque l'objectif du jour est atteint.

## 4. Statistiques hebdomadaires
- **Vue semaine complète (Lundi → Dimanche)** avec navigation vers les semaines précédentes.
- **Moyenne de pas sur la semaine** mise en avant + **évolution** par rapport à la semaine précédente.
- **Objectif de moyenne hebdomadaire** (ex. 10 000 pas/jour en moyenne) : la semaine est réussie si la moyenne hebdomadaire ≥ l'objectif, même si certains jours sont en dessous et d'autres au-dessus (ex. 8 000 un jour et 12 000 le lendemain).
- **Progression jour par jour** visualisée clairement par rapport à l'objectif.

## 5. Système de Séries (Streaks)
- **Série quotidienne :** nombre de jours consécutifs ≥ objectif quotidien (ex. ≥ 10 000 pas).
- **Jour Joker / Repos :** mécanisme permettant de sauter un jour (repos, imprévu) sans casser la série quotidienne en cours.
- **Série hebdomadaire :** nombre de semaines consécutives réussies, calculées sur la **moyenne de la semaine ≥ objectif de moyenne hebdomadaire** (ex. *« 2 semaines de suite réussies »*).
- **Records personnels :** meilleure série quotidienne et meilleure série hebdomadaire.

## 6. Évolutions v1.1
- Distance en kilomètres et étages montés mis en avant directement sous le cadran dans l'écran Aujourd'hui.
- Histogramme horaire (0h à 23h) coloré en dégradé continu de ≤ 300 pas/h (rouge) à ≥ 2 000 pas/h (vert), affiché dans Aujourd'hui et accessible au toucher pour chacun des 7 derniers jours dans la vue Semaine.
- Total de kilomètres parcourus sur la semaine affiché en pied de page de la vue Semaine.

## 7. Évolutions v1.2
- Onglet Statistiques avec calendrier mensuel navigable mois par mois.
- Jours en vert pour l'objectif atteint, en doré pour le palier bonus, avec des liaisons entre jours consécutifs d'une série.
- Marqueur violet réservé aux jours sauvés avec un joker.
- Jeu de données du simulateur étendu aux 6 semaines précédentes.
- Tests unitaires du calendrier (`CalendarMonthEngineTests`).

## 8. Évolutions v1.3
- Séries dorées (`currentGoldStreak`, `bestGoldStreak`) pour les jours consécutifs ayant atteint le palier doré, sans prolongation par un jour simple ni par un joker.
- Liaisons dorées dans le calendrier Statistiques (`CalendarStreakLinkKind`) et meilleure série dorée du mois (`bestGoldStreakInMonth`).
- Rétrocompatibilité de `WidgetSnapshot` (`goldStreak`, `activeStreak`).
- Affichage de la série en cours sur le widget moyen (`Série dorée : X jours` ou `Série : X jours`) et sur le widget d'écran verrouillé.
- Jeu de données simulateur enrichi et nouveaux tests unitaires.

## 9. Évolutions v1.4
- Grand widget hebdomadaire `LargeWeeklyWidgetView` (`.systemLarge`, 4×4) avec le détail du lundi au dimanche, le jour en cours mis en évidence, la moyenne et la série active.
- Champs hebdomadaires dans `WidgetSnapshot` (`WidgetWeekDay`, `weekDays`, `weekNumber`, `weekRangeLabel`, totaux et écart avec la semaine précédente), rétrocompatibles avec les instantanés v1.0 à v1.3.
- Rattrapage sur 7 jours (`backfillLast7Days`) dans `StepsTimelineProvider` pour garder la semaine à jour dans le widget.
- Nouveaux tests unitaires dans `StepMetricsEngineTests` et `SharedStepStoreTests` sur les champs hebdomadaires, le `placeholder` et la rétrocompatibilité.

## 10. Évolutions v1.5
- Refonte du widget moyen (`MediumChronoWidgetView`) selon la variante B (« Registre horloger ») : cadran agrandi à 12 index (`ChronoDialView`) sur fond sombre `#151518`, pourcentage centré, compteur et statut à droite, puis sous-registres série et moyenne.
- Agrandissement du petit widget (`SmallChronoWidgetView`) avec un cadran posé sur le fond sombre `#0B0B0D` et des marges réduites.
- Suppression de la mention des pas restants dans l'ensemble des widgets (le grand widget affiche l'objectif hebdomadaire moyen par jour à la place), bordure neutre en filet sur les widgets et retrait du libellé `GOLD` en capitales au centre du cadran.
- Coloration du compteur de pas selon le palier (`ChronoColorScale.stepCountColor(for:)`) : blanc `#F5F5F7` en cours, vert `#1BDE6D` dès l'objectif principal atteint, doré `#E8C55A` dès le palier doré, appliquée aux cadrans, aux widgets et aux fiches de détail des onglets Semaine et Statistiques.
- Exclusion des jours jokers du calcul de la moyenne hebdomadaire (`StepMetricsEngine`) et de la série hebdomadaire (`StreakCalculator`) : un jour protégé par un joker sort du total et du diviseur de la moyenne, tandis que le total brut de pas de la semaine reste inchangé.
- Mise à jour et ajout de tests unitaires dans `ChronoColorScaleTests`, `StepMetricsEngineTests` et `StreakCalculatorTests` sur les couleurs par palier, l'exclusion des jours jokers et les séries hebdomadaires.

---

## Feuille de route
1. [x] Définition et validation des fonctionnalités
2. [ ] Choix du design (widgets + écran principal + statistiques)
3. [ ] Architecture technique & création du repo GitHub
4. [ ] Développement SwiftUI + WidgetKit + Notifications
5. [ ] Installation sur iPhone & configuration du renouvellement automatique (SideStore)
6. [x] Version 1.1 : histogramme horaire, km et étages sous le cadran, km hebdomadaires
7. [x] Version 1.2 : onglet Statistiques, calendrier mensuel, marqueur joker violet et tests `CalendarMonthEngineTests`
8. [x] Version 1.3 : séries dorées, liaisons dorées du calendrier, rétrocompatibilité `WidgetSnapshot` et série en cours sur les widgets moyen et écran verrouillé
9. [x] Version 1.4 : grand widget `.systemLarge` (`LargeWeeklyWidgetView`), champs hebdomadaires rétrocompatibles dans `WidgetSnapshot`, rattrapage sur 7 jours dans `StepsTimelineProvider` et nouveaux tests unitaires
10. [x] Version 1.5 : widget moyen « Registre horloger » (cadran 12 index `#151518`), petit widget agrandi (`#0B0B0D`), suppression des pas restants dans les widgets, coloration du compteur de pas par palier dans l'application et les widgets, moyenne et série hebdomadaires hors jours jokers, et tests unitaires
