# Installer Steps avec SideStore

Ce guide explique comment installer `Steps.ipa` sur un iPhone personnel avec un compte Apple gratuit, garder les widgets actifs et renouveler la signature automatiquement tous les 3 jours.

## Prérequis

Il faut un iPhone sous iOS 17 ou plus récent, [SideStore](https://sidestore.io/) déjà installé et configuré avec StosVPN (ou le VPN local utilisé par votre version de SideStore), ainsi que l'archive `Steps.ipa`.

Vous pouvez récupérer `Steps.ipa` depuis GitHub Actions : ouvrez l'onglet Actions du dépôt, sélectionnez le dernier run réussi du workflow « iOS CI », puis téléchargez l'artefact `Steps-unsigned-ipa` et décompressez-le sur l'iPhone (dans l'application Fichiers) pour obtenir `Steps.ipa`.

Avec un compte Apple gratuit, iOS limite la durée de validité de la signature à 7 jours et autorise 3 applications installées en même temps (dont SideStore) ainsi que 10 identifiants d'application (App IDs) sur une période glissante de 7 jours. Steps consomme 2 App IDs : `com.squenger.steps` pour l'application et `com.squenger.steps.widget` pour l'extension widget.

## Installation et conservation des widgets

1. Ouvrez SideStore et allez dans l'onglet « My Apps ».
2. Touchez le bouton `+` et choisissez `Steps.ipa` dans Fichiers.
3. Quand SideStore demande comment gérer les extensions, activez impérativement **Keep App Extensions** (ne choisissez pas « Remove App Extensions »). Sans cette option, SideStore retire `StepsWidget.appex` et aucun widget n'apparaît sur iOS.
4. Attendez la fin de l'installation. Lors de la signature avec un compte gratuit, SideStore réécrit automatiquement le groupe d'applications et inscrit sa valeur dans `ALTAppGroups` : `SharedStepStore.resolvedAppGroupID()` détecte cette clé au lancement pour que l'application et les widgets continuent de lire les mêmes données.

Au premier lancement de Steps, acceptez l'accès à « Mouvement et forme physique » pour permettre la lecture de `CMPedometer`, puis autorisez les notifications si vous souhaitez recevoir les rappels et alertes de série.

Pour ajouter un widget, maintenez le doigt sur l'écran d'accueil (ou l'écran verrouillé), touchez `+`, cherchez « Steps » et choisissez le format petit, moyen ou écran verrouillé.

## Renouvellement automatique tous les 3 jours

Sans renouvellement, l'application cesse de s'ouvrir au bout de 7 jours. Planifier un rafraîchissement tous les 3 jours en Wi-Fi pendant la charge laisse une marge confortable si l'iPhone manque une exécution.

1. Ouvrez l'application **Raccourcis** sur l'iPhone.
2. Allez dans l'onglet **Automatisation** et touchez `+`.
3. Choisissez **Heure de la journée**, réglez une heure pendant laquelle l'iPhone est généralement en charge et en Wi-Fi (par exemple 03 h 30), sélectionnez une répétition hebdomadaire ou mensuelle selon votre préférence, puis choisissez **Exécuter immédiatement**. Pour un intervalle strict de 3 jours, vous pouvez cocher par exemple lundi, jeudi et dimanche (ou utiliser une date de référence dans un raccourci récurrent).
4. Créez un nouveau raccourci vide et ajoutez les étapes suivantes :
   - Vérifiez que l'iPhone est en charge (action « Obtenir l'état de la batterie », puis `Si` « Est en charge »).
   - Vérifiez que le Wi-Fi est actif (action « Obtenir les détails du réseau », type `Wi-Fi`, ou « Obtenir le nom du réseau » non vide).
   - Activez le VPN local requis par SideStore si nécessaire (action « Définir le VPN » sur `Connecter` pour StosVPN / WireGuard).
   - Ajoutez une courte pause de 3 secondes pour laisser le tunnel se monter.
   - Ajoutez l'action **Refresh All Apps** fournie par SideStore.
   - Si vous préférez couper le VPN après coup, ajoutez une action « Définir le VPN » sur `Déconnecter` après la mise à jour.

Pensez à vérifier manuellement dans SideStore la première fois que la tâche tourne bien sans demander d'intervention, et vérifiez que les notifications de Raccourcis signalent l'exécution si un blocage survient.

## Dépannage courant

Si le widget n'apparaît pas dans la galerie iOS, désinstallez Steps et réinstallez `Steps.ipa` en vérifiant que l'option « Keep App Extensions » est bien cochée. Redémarrez l'iPhone si iOS met encore l'ancienne liste d'extensions en cache.

Si le compteur du widget ne change plus après une réinstallation, ouvrez une fois l'application Steps pour déclencher l'autorisation `CoreMotion` et le rafraîchissement initial de la base partagée, puis utilisez le bouton « Actualiser » du widget.

Si SideStore échoue à renouveler avec une erreur d'App IDs, vérifiez dans les réglages de SideStore que le nombre total d'identifiants actifs sur les 7 derniers jours ne dépasse pas 10.
