# Steps

Podomètre iOS personnel écrit en SwiftUI et WidgetKit, sans compte Apple Developer payant ni dépendance à HealthKit. Les pas viennent directement du capteur `CMPedometer` de l'iPhone (`CoreMotion`).

## Fonctions principales

L'application lit le compteur en temps réel lorsqu'elle est ouverte et conserve un historique local sans limite de durée, au-delà des 7 jours natifs de `CMPedometer`. Au lancement, elle rattrape automatiquement les jours manqués sur la dernière semaine.

Par défaut, l'objectif quotidien est fixé à 10 000 pas, l'objectif doré (« Jour doré ») à 15 000 pas, l'objectif de moyenne hebdomadaire à 10 000 pas par jour et la limite de jokers à 1 jour par semaine. Tous ces seuils sont réglables dans l'application.

Les widgets petit, moyen et écran verrouillé affichent un anneau dont la teinte suit la progression jusqu'à l'objectif principal, puis un anneau doré jusqu'au palier bonus. Les widgets petit et moyen agrandissent leur cadran ; le widget moyen adopte le rendu « Registre horloger », avec 12 index sur fond sombre `#151518`. Le grand widget (4×4, `.systemLarge`) présente la semaine complète du lundi au dimanche, avec le jour en cours mis en évidence. Aucun widget n'indique le nombre de pas restants. Dans les widgets comme dans l'application, le nombre de pas change de couleur selon le palier : blanc `#F5F5F7` en cours, vert `#1BDE6D` dès l'objectif principal atteint, doré `#E8C55A` dès le palier doré. Lorsqu'une série est en cours, les widgets moyen (`Série dorée` ou `Série`), grand et écran verrouillé l'affichent. Un bouton « Actualiser » (`AppIntent` iOS 17) force la mise à jour sans ouvrir l'application.

Le suivi inclut aussi des règles de notification configurables (rappels conditionnels, alerte de série en danger en soirée, félicitations quand l'objectif est atteint), une vue semaine complète du lundi au dimanche avec comparaison à la semaine précédente, ainsi que trois séries : quotidienne (avec jour joker), dorée (jours consécutifs ayant atteint le palier doré, sans prolongation par un jour simple ni par un joker) et hebdomadaire sur la moyenne. Pour le calcul de la moyenne hebdomadaire et de la série hebdomadaire, un jour protégé par un joker est exclu du total et du diviseur de la moyenne.

Dans l'écran Aujourd'hui, la distance en kilomètres et les étages montés s'affichent directement sous le cadran, suivis d'un histogramme horaire en dégradé continu (de ≤ 300 pas/h en rouge jusqu'à ≥ 2 000 pas/h en vert). Dans l'onglet Semaine, toucher l'un des 7 derniers jours ouvre son histogramme heure par heure, et le pied de page indique la distance totale parcourue sur la semaine.

L'onglet Statistiques affiche un calendrier mensuel que l'on parcourt mois par mois. Les jours où l'objectif est atteint sont verts, ceux du palier bonus sont dorés et les jours sauvés avec un joker portent un marqueur violet. Des liaisons relient les jours consécutifs d'une série ; un trait doré distinct unit deux jours successifs du palier doré. Toucher une date ouvre sa fiche de détail, avec accès à l'histogramme horaire sur les 7 derniers jours.

## Structure du dépôt

Le projet repose sur XcodeGen (`project.yml`) pour éviter de versionner `Steps.xcodeproj`. Trois cibles sont définies :

- `Steps` : application iOS principale (`StepsApp/` et `Shared/`), identifiant `com.squenger.steps`, qui embarque l'extension widget.
- `StepsWidget` : extension WidgetKit (`StepsWidget/` et `Shared/`), identifiant `com.squenger.steps.widget`, compilée avec `APPLICATION_EXTENSION_API_ONLY`.
- `StepsTests` : tests unitaires (`StepsTests/`), identifiant `com.squenger.steps.tests`, hébergés par `Steps`.

Les deux cibles applicatives partagent le groupe `group.com.squenger.steps` défini dans `StepsApp/Steps.entitlements` et `StepsWidget/StepsWidget.entitlements`. Les fichiers de documentation sont rangés dans `docs/` (`plan-d-action.md`, `design-chronographe.md` et `INSTALL-SIDESTORE.md`).

## Compiler sur Mac avec Xcode

Prérequis : macOS avec Xcode 16 (cible minimale iOS 17.0) et [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
xcodegen generate && open Steps.xcodeproj
```

Dans Xcode, sélectionnez la cible `Steps` (et `StepsWidget`) pour renseigner votre équipe personnelle dans Signing & Capabilities si vous installez directement par câble. Pour lancer les tests unitaires, utilisez le schéma `Steps` avec `Cmd+U`.

## Compilation continue sur GitHub Actions

Le workflow `.github/workflows/ios-ci.yml` s'exécute à chaque `push` ou `pull_request` sur `main`, ainsi qu'à la demande (`workflow_dispatch`), sur `macos-15-intel`. Il génère le projet avec XcodeGen, lance `StepsTests` sur un simulateur iPhone disponible, compile `Steps` en configuration `Release` sans signature, vérifie la présence de `PlugIns/StepsWidget.appex`, puis publie `Steps.ipa` sous le nom d'artefact `Steps-unsigned-ipa` (conservé 30 jours).

## Installation sur iPhone

La marche à suivre complète pour signer et installer `Steps.ipa` gratuitement avec SideStore, puis renouveler l'application automatiquement tous les 3 jours via Raccourcis iOS, se trouve dans [docs/INSTALL-SIDESTORE.md](docs/INSTALL-SIDESTORE.md). Les choix visuels et la palette sont documentés dans [docs/design-chronographe.md](docs/design-chronographe.md).
