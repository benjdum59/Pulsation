# Spécification fonctionnelle et technique --- Application watchOS

**Version :** 1.0\
**Date :** 26 novembre 2026\
**Plateforme :** Apple watchOS uniquement\
**Modèle économique :** Freemium avec achat intégré unique

Ce document décrit les fonctionnalités à implémenter et propose une
architecture cible. Il doit être utilisé par Codex comme référence,
après analyse du projet existant. **Ne pas réécrire ou restructurer le
projet avant d'avoir inspecté son architecture, ses conventions et son
fonctionnement actuel.**

------------------------------------------------------------------------

## 1. Objectifs et principes

L'application est un métronome exclusivement watchOS. Elle propose un
mode gratuit et des fonctionnalités Pro déverrouillées par un achat
intégré unique.

Principes directeurs :

-   Conserver une interface simple, adaptée à l'Apple Watch.
-   Réutiliser le BPM défini sur le premier écran comme BPM initial des
    modes.
-   Centraliser la planification des pulsations dans un moteur commun.
-   Séparer la logique musicale de la restitution audio et haptique.
-   Centraliser les droits Pro dans un seul service StoreKit.
-   Ne pas introduire de complexité architecturale inutile.
-   Préserver les fonctionnalités existantes du projet.

## 2. Modèle économique et droits

### 2.1 Offre gratuite

-   Mode Libre.
-   Haptique Medium.
-   Réglage du BPM déjà présent dans l'application.

### 2.2 Offre Pro

Un seul achat intégré non consommable déverrouille définitivement
**toutes** les fonctionnalités Pro :

-   Mode Silence.
-   Mode Progressif.
-   Patterns haptiques supplémentaires.
-   Accents haptiques.
-   Désactivation du son pour utiliser le métronome en mode haptique seul.

Aucun achat additionnel ni abonnement ne doit être nécessaire.

### 2.3 Achat intégré

-   Type StoreKit : `Non-Consumable`.
-   Identifiant produit proposé : `com.<bundle-identifier>.pro.lifetime`
    (à adapter au Bundle ID réel).
-   Prix cible : 0,99 € dans la boutique française, sous réserve de la
    grille tarifaire App Store Connect.
-   Le prix affiché dans l'application doit provenir du produit StoreKit
    ; ne pas coder en dur « 0,99 € » dans l'interface.
-   Prévoir l'achat, la vérification des transactions, l'écoute des
    mises à jour et la restauration des achats.
-   L'accès Pro doit être déterminé à partir des droits StoreKit
    vérifiés, et non d'un simple booléen UserDefaults.
-   Prévoir StoreKit Configuration pour les tests locaux et le
    Sandbox/TestFlight pour les tests de bout en bout.
-   Pour l'accès personnel gratuit à la version App Store, prévoir un
    code d'offre gratuit à usage limité pour le produit Pro dans App
    Store Connect. Le code se crée lorsque le produit est approuvé et
    l'app prête à être distribuée ; il se rachète via l'App Store, puis
    StoreKit restaure le droit Pro sur l'appareil utilisant le même
    compte Apple.

### 2.4 Badges et accès verrouillés

Afficher un petit badge discret `PRO` à côté de chaque fonctionnalité
payante tant qu'elle est verrouillée pour l'utilisateur.

Fonctionnalités portant le badge :

-   Mode Silence.
-   Mode Progressif.
-   Option de désactivation du son.
-   Chaque pattern haptique supplémentaire.
-   Option d'accents haptiques.

Le badge doit être visuellement secondaire et cohérent dans toute
l'application. Après vérification de l'achat et activation du droit Pro,
masquer les badges `PRO` puisque les fonctionnalités ne sont plus
verrouillées.

Pour un utilisateur Free, sélectionner une fonctionnalité verrouillée
ouvre une présentation de l'offre Pro avec le prix StoreKit et une
action d'achat. Une action de restauration doit également être
accessible depuis cet écran ou les réglages.

L'utilisateur Free peut activer le son, mais sa désactivation est une
fonctionnalité Pro. Le réglage du son porte donc un badge `PRO`. Si un
utilisateur Free tente de le désactiver, présenter l'offre Pro sans
modifier le réglage. Pour un utilisateur Pro, le son peut être désactivé
et le métronome continue avec les haptiques activées.

Pour un utilisateur Pro, les fonctionnalités sont accessibles
normalement ; l'achat ne doit pas être proposé à nouveau.

------------------------------------------------------------------------

## 3. Spécification fonctionnelle des modes

### 3.1 Mode Libre --- gratuit

-   Le métronome joue continuellement au BPM défini sur le premier
    écran.
-   La restitution audio et haptique suit les réglages disponibles.
-   Le tempo ne change pas automatiquement.
-   La session continue jusqu'à l'arrêt manuel, sous réserve des
    capacités d'exécution réellement prises en charge par watchOS.

### 3.2 Mode Silence --- Pro

**Principe :** quatre pulsations actives, puis quatre pulsations
silencieuses, en boucle.

Pour chaque cycle de huit pulsations :

  Position dans le cycle   Son   Haptique
  ------------------------ ----- ----------
  1 à 4                    Oui   Oui
  5 à 8                    Non   Non

Règles :

-   Les pulsations actives utilisent le BPM courant, initialement celui
    défini sur le premier écran.
-   Les quatre pulsations silencieuses durent exactement l'équivalent de
    quatre intervalles au BPM courant.
-   Le silence est un silence complet : ni son ni retour haptique.
-   Le cycle recommence automatiquement après la huitième pulsation.
-   Le BPM ne change pas automatiquement dans ce mode.
-   Le compteur de cycle repart de zéro à chaque nouveau démarrage.
-   L'arrêt interrompt immédiatement le cycle.
-   Si une modification du BPM est permise pendant une session, elle
    doit s'appliquer sans dérégler la position dans le cycle ; sinon,
    figer le BPM pendant la session. Choisir et documenter le
    comportement en cohérence avec l'interface existante.

Exemple à 120 BPM : un intervalle vaut 0,5 seconde ; quatre pulsations
actives occupent quatre intervalles, suivies de quatre intervalles sans
son ni haptique. Le cycle complet dure 4 secondes.

**Précision de comptage :** les pulsations actives correspondent aux
positions 1, 2, 3 et 4 ; les positions 5, 6, 7 et 8 sont silencieuses.
Ne pas produire une pulsation au début de la phase silencieuse.

### 3.3 Mode Progressif --- Pro

**Principe :** augmenter le tempo de 4 BPM toutes les huit pulsations,
jusqu'à atteindre deux fois le BPM initial.

-   Le BPM initial est celui affiché/défini sur le premier écran au
    démarrage de la session.
-   Capturer ce BPM au démarrage et le conserver comme référence pendant
    toute la session.
-   Le BPM cible est calculé automatiquement :
    `BPM cible = BPM initial × 2`.
-   Le tempo augmente de 4 BPM après chaque groupe de huit pulsations.
-   Le BPM ne dépasse jamais la cible.
-   Une fois la cible atteinte, le métronome continue à ce BPM jusqu'à
    l'arrêt manuel.
-   Il n'y a pas de durée totale ni d'arrêt automatique.
-   Le compteur de progression repart de zéro à chaque nouveau
    démarrage.

Formule de référence, avec une numérotation des pulsations commençant à
1 :

``` swift
let targetBPM = initialBPM * 2
let completedSteps = (beatNumber - 1) / 8
let currentBPM = min(initialBPM + completedSteps * 4, targetBPM)
```

Le changement de tempo intervient à la pulsation 9, 17, 25, etc. Le
premier groupe de huit pulsations est joué au BPM initial.

Exemple avec un BPM initial de 80 :

  Pulsations           BPM
  ------------------ -----
  1--8                  80
  9--16                 84
  17--24                88
  25--32                92
  ...                  ...
  153--160             156
  161 et suivantes     160

Si le BPM initial n'est pas compatible avec des incréments exacts de 4
jusqu'au double, le dernier palier est plafonné à la cible. Exemple :
départ à 81 BPM, cible à 162 BPM ; la séquence atteint 161 BPM puis
passe à 162 BPM au palier suivant.

Valider les bornes du BPM selon les limites déjà appliquées par
l'application. Si le double du BPM initial dépasse la limite technique
ou produit un tempo non pris en charge, gérer ce cas explicitement et ne
jamais dépasser la limite autorisée.

### 3.4 Changement du BPM pendant une session

Le BPM initial des modes est une valeur capturée au démarrage.

Recommandation :

-   Le BPM initial est figé pendant la session.
-   Dans le mode Progressif, les paliers sont calculés depuis cette
    valeur figée.
-   Ne pas laisser une modification de l'écran principal recalculer la
    cible au milieu d'une session.
-   Si l'interface actuelle autorise une modification du tempo pendant
    la lecture, analyser le comportement existant et conserver une
    expérience cohérente ; sinon, désactiver ou différer les
    modifications pendant la session.

------------------------------------------------------------------------

## 4. Fonctionnalités haptiques

### 4.1 Offre gratuite

-   Le pattern Medium existant reste disponible gratuitement.
-   Le comportement actuel doit être conservé autant que possible.

### 4.2 Offre Pro : patterns supplémentaires

-   Proposer des patterns haptiques supplémentaires, identifiés
    individuellement par un badge `PRO`.
-   Les patterns doivent être sélectionnables dans les réglages.
-   Le pattern choisi s'applique aux pulsations actives.
-   Le mode Silence ne doit produire aucune haptique pendant sa phase
    silencieuse, quel que soit le pattern sélectionné.

**Contrainte watchOS :** ne pas supposer qu'une intensité haptique
arbitraire (faible/moyenne/forte) peut être définie par une valeur
numérique. Vérifier les API réellement disponibles pour la version
minimale de watchOS du projet. Les variations doivent s'appuyer sur les
types ou séquences haptiques pris en charge. Ne pas promettre une
intensité que l'API ne permet pas de contrôler.

### 4.3 Offre Pro : accents haptiques

-   Ajouter une option d'activation/désactivation des accents haptiques.
-   En mesure 4/4, accentuer le premier temps ; les autres temps
    utilisent le pattern normal.
-   Pour commencer, appliquer l'accent sur le premier temps de chaque
    mesure de quatre pulsations.
-   Dans le mode Silence, aucun accent ni retour haptique ne doit être
    envoyé pendant les quatre temps silencieux.
-   Si l'application ne possède pas encore de notion de mesure,
    introduire une configuration simple à quatre temps sans imposer une
    refonte du métronome.

L'accent doit être implémenté uniquement avec les capacités haptiques
réellement supportées par watchOS. Si une différence fiable ne peut pas
être produite, l'indiquer clairement et proposer une alternative
réalisable plutôt que simuler une intensité inexistante.

------------------------------------------------------------------------

## 5. Architecture Swift recommandée

L'architecture cible est une séparation légère de type MVVM + Domain. Il
s'agit d'une direction, pas d'une obligation de réécrire le projet.
Adapter les noms, dossiers et conventions à l'existant.

### 5.1 Responsabilités

**Presentation / SwiftUI**

-   Afficher le BPM, les modes et les réglages.
-   Afficher les badges `PRO`.
-   Présenter l'offre Pro pour les fonctionnalités verrouillées.
-   Transmettre les commandes au ViewModel.
-   Ne pas contenir les règles de calcul des modes.

**MetronomeViewModel**

-   Exposer l'état observable de l'application.
-   Gérer les actions démarrer, arrêter et sélectionner un mode.
-   Fournir la configuration de session au moteur.
-   Exposer le statut Pro provenant du service d'achat.
-   Gérer l'état d'affichage de l'offre Pro.

**MetronomeEngine**

-   Orchestrer une session de métronome.
-   Maintenir le numéro de pulsation et le BPM courant.
-   Utiliser la stratégie du mode sélectionné.
-   Produire des événements de pulsation.
-   Coordonner le scheduler, l'audio et l'haptique.
-   Annuler proprement les tâches lors de l'arrêt.

**Strategies**

-   Définir les règles propres à chaque mode.
-   Ne pas dépendre de SwiftUI, StoreKit, AVFoundation ou WatchKit.
-   Être testables avec des tests unitaires simples.

**AudioService**

-   Gérer la restitution audio.
-   Respecter les contraintes de session audio watchOS.
-   Ne pas contenir les règles de progression ou de silence.

**HapticService**

-   Traduire un événement de pulsation en retour haptique pris en
    charge.
-   Gérer les patterns et accents Pro.
-   Ne produire aucun retour lors d'un événement silencieux.

**PurchaseService**

-   Charger le produit StoreKit.
-   Effectuer et vérifier les achats.
-   Écouter les mises à jour de transactions.
-   Calculer le droit Pro à partir de `Transaction.currentEntitlements`.
-   Permettre la restauration/synchronisation des achats.
-   Fournir une seule propriété de droit global, par exemple `isPro`.

**SettingsService**

-   Persister les préférences non transactionnelles : BPM, pattern
    sélectionné, accents activés, etc.
-   Ne pas être la source d'autorité du droit Pro.

### 5.2 Organisation de fichiers indicative

``` text
App/
└── MetronomeApp.swift

Presentation/
├── Main/
│   ├── MainView.swift
│   └── MainViewModel.swift
├── Settings/
│   └── SettingsView.swift
└── Pro/
    └── ProPaywallView.swift

Domain/
├── Models/
│   ├── MetronomeMode.swift
│   ├── MetronomeConfiguration.swift
│   ├── BeatEvent.swift
│   └── HapticPattern.swift
├── Strategies/
│   ├── MetronomeStrategy.swift
│   ├── FreeModeStrategy.swift
│   ├── SilenceModeStrategy.swift
│   └── ProgressiveModeStrategy.swift
└── Engine/
    ├── MetronomeEngine.swift
    └── BeatScheduler.swift

Infrastructure/
├── Audio/
│   └── AudioService.swift
├── Haptics/
│   └── HapticService.swift
├── Purchases/
│   └── PurchaseService.swift
└── Persistence/
    └── SettingsService.swift
```

Ne créer que les fichiers réellement utiles au projet existant.

### 5.3 Modèles métier indicatifs

``` swift
enum MetronomeMode {
    case free
    case silence
    case progressive
}

struct MetronomeConfiguration {
    let initialBPM: Int
    let mode: MetronomeMode
    let beatsPerMeasure: Int
    let silenceActiveBeats: Int
    let silenceMutedBeats: Int
    let progressiveInterval: Int
    let progressiveIncrement: Int
}
```

Événement produit par le moteur :

``` swift
struct BeatEvent {
    let beatNumber: Int
    let bpm: Int
    let shouldPlaySound: Bool
    let shouldPlayHaptic: Bool
    let isAccent: Bool
}
```

Ces extraits sont des exemples de conception à adapter au code réel.
Ajouter `Equatable`, `Sendable`, des types de valeur ou des annotations
d'isolation selon les besoins et la version de Swift du projet.

### 5.4 Stratégies de mode

Utiliser une abstraction de stratégie si elle simplifie réellement le
code. Chaque stratégie détermine le BPM et les sorties attendues pour
une pulsation donnée.

Exemple de contrat possible :

``` swift
protocol MetronomeStrategy {
    func event(
        for beatNumber: Int,
        initialBPM: Int,
        configuration: MetronomeConfiguration
    ) -> BeatEvent
}
```

Le moteur orchestre les événements ; les stratégies ne déclenchent pas
directement le son ou les vibrations.

### 5.5 Planification temporelle

-   Privilégier Swift Concurrency et une horloge monotone telle que
    `ContinuousClock` si cela convient à la version cible.
-   Éviter une boucle qui attend la durée d'un battement après la fin du
    traitement précédent : cela accumule la latence.
-   Calculer les échéances depuis une référence temporelle et gérer
    explicitement les changements de BPM.
-   Annuler les tâches à l'arrêt et éviter les tâches concurrentes
    multiples.
-   Vérifier la précision réellement obtenue sur appareil physique.

La planification des événements et leur restitution audio/haptique
doivent rester séparées. La latence audio et la latence haptique peuvent
différer.

------------------------------------------------------------------------

## 6. Contraintes spécifiques à watchOS

### 6.1 Exécution en arrière-plan et écran abaissé

Ne pas supposer qu'une `Task`, un `Timer` ou `ContinuousClock` garantit
à lui seul la poursuite du métronome lorsque l'application passe en
arrière-plan ou que l'utilisateur baisse le poignet.

Avant d'implémenter cette partie :

1.  Identifier le comportement actuellement attendu par l'application.
2.  Vérifier les mécanismes watchOS disponibles pour maintenir une
    session audio ou une session d'entraînement, selon le cas d'usage
    réel.
3.  Ne pas utiliser `HKWorkoutSession` uniquement comme contournement
    technique sans valider que l'application et son usage justifient
    cette session.
4.  Vérifier les règles App Store et les comportements réels sur la
    version minimale de watchOS ciblée.
5.  Documenter les limites observées sur appareil.

Ne pas promettre un fonctionnement continu en arrière-plan tant qu'il
n'a pas été vérifié sur une Apple Watch physique.

### 6.2 Audio et haptique

-   Vérifier les catégories et modes de session audio appropriés.
-   Vérifier les limites de lecture audio en arrière-plan.
-   Vérifier les restrictions haptique lorsque l'application n'est pas
    au premier plan.
-   Respecter le mode silencieux et les réglages système lorsque
    nécessaire.
-   Ne pas lancer des appels haptique pendant les phases silencieuses.

### 6.3 Compatibilité

Avant de choisir une API, relever :

-   La version minimale de watchOS du projet.
-   La version de Swift et de Xcode.
-   Les API déjà utilisées pour le son et les vibrations.
-   Les capacités réelles des appareils visés.

------------------------------------------------------------------------

## 7. Tests et critères d'acceptation

### 7.1 Tests du mode Silence

-   Pulsations 1 à 4 : son et haptique activés.
-   Pulsations 5 à 8 : son et haptique désactivés.
-   Pulsation 9 : reprise du son et de l'haptique.
-   Le cycle recommence toutes les huit pulsations.
-   Le BPM reste constant.
-   L'arrêt interrompt le cycle.
-   Le compteur repart à 1 au prochain démarrage.

### 7.2 Tests du mode Progressif

Pour un BPM initial de 80 :

-   Pulsations 1 à 8 : 80 BPM.
-   Pulsations 9 à 16 : 84 BPM.
-   Pulsations 17 à 24 : 88 BPM.
-   Pulsations 153 à 160 : 156 BPM.
-   À partir de la pulsation 161 : 160 BPM.
-   Le BPM ne dépasse jamais 160.
-   Le BPM initial est capturé au démarrage.
-   Le compteur repart à 1 au prochain démarrage.

Ajouter des tests avec un BPM initial non multiple de 4 afin de vérifier
le plafonnement exact à deux fois le BPM initial.

### 7.3 Tests des haptiques

-   Medium reste disponible pour un utilisateur Free.
-   Les patterns supplémentaires sont verrouillés pour Free.
-   Les patterns supplémentaires sont accessibles pour Pro.
-   Les accents peuvent être activés/désactivés pour Pro.
-   Aucun retour haptique n'est émis pendant la phase silencieuse.
-   Les tests ne doivent pas prétendre vérifier la sensation physique ;
    valider les événements et les appels au service via des doublures.

### 7.4 Tests des droits Pro

-   Un utilisateur Free ne peut pas lancer Silence ou Progressif.
-   Un utilisateur Pro peut lancer tous les modes.
-   Un achat vérifié débloque toutes les fonctionnalités Pro.
-   Une transaction non vérifiée ne débloque pas Pro.
-   Une restauration/synchronisation récupère le droit Pro.
-   Le droit reste disponible après fermeture et relance de
    l'application.
-   Les badges Pro disparaissent après l'achat vérifié et les
    fonctionnalités deviennent accessibles.

### 7.5 Tests d'interface

-   Chaque fonctionnalité payante affiche le badge `PRO`.
-   La sélection d'une fonctionnalité Pro par un utilisateur Free
    présente l'offre.
-   Le prix affiché est celui retourné par StoreKit.
-   L'utilisateur peut annuler l'achat sans être considéré comme Pro.
-   Une erreur d'achat est présentée clairement.
-   Une action de restauration est accessible.

------------------------------------------------------------------------

## 8. Plan d'implémentation recommandé pour Codex

Travailler par étapes courtes. Après chaque étape, compiler et exécuter
les tests disponibles.

### Étape 1 --- Audit du projet

-   Inspecter l'ensemble du projet et ses points d'entrée.
-   Identifier l'architecture existante, les vues, le ViewModel, le
    moteur, le son et les haptiques.
-   Relever les versions de Swift, Xcode et watchOS ciblées.
-   Identifier les comportements à préserver.
-   Présenter un plan d'intégration avant toute refonte importante.

**Livrable :** résumé de l'existant et plan d'implémentation adapté au
dépôt.

### Étape 2 --- Logique métier

-   Ajouter ou adapter les modèles de mode et de configuration.
-   Implémenter les règles Free, Silence et Progressif.
-   Ajouter les tests unitaires des calculs de pulsation et de BPM.
-   Ne pas modifier encore les achats.

**Livrable :** logique métier testée indépendamment de watchOS.

### Étape 3 --- Moteur et scheduler

-   Intégrer les stratégies au moteur existant.
-   Centraliser le comptage des pulsations et la planification.
-   Gérer l'annulation, l'arrêt et le redémarrage.
-   Vérifier l'absence de dérive temporelle évidente.

**Livrable :** modes opérationnels dans le moteur.

### Étape 4 --- Audio et haptiques

-   Relier les événements du moteur aux services audio et haptique.
-   Ajouter les patterns et accents pris en charge.
-   Vérifier le silence complet du mode Silence.
-   Tester sur Apple Watch physique.

**Livrable :** restitution sonore et haptique conforme aux événements.

### Étape 5 --- StoreKit 2 et verrouillage Pro

-   Créer le produit non consommable.
-   Implémenter l'achat, la vérification, les transactions mises à jour
    et la restauration.
-   Centraliser le droit `isPro`.
-   Verrouiller les modes et réglages Pro pour Free.
-   Ajouter les badges et la présentation de l'offre.

**Livrable :** parcours Free/Pro complet avec tests StoreKit.

### Étape 6 --- Validation watchOS

-   Tester les différents modes à plusieurs BPM.
-   Vérifier la précision et la stabilité.
-   Tester écran actif, poignet abaissé et transitions d'application.
-   Vérifier les limites audio/haptiques de watchOS.
-   Corriger les problèmes d'accessibilité et d'ergonomie propres à
    l'Apple Watch.

**Livrable :** version candidate validée sur appareil.

------------------------------------------------------------------------

## 9. Consignes à Codex

1.  Commencer par auditer le projet ; ne pas supposer que la structure
    proposée correspond à l'existant.
2.  Ne pas supprimer de fonctionnalité existante sans justification et
    validation.
3.  Ne pas effectuer de refonte globale si une intégration locale
    suffit.
4.  Ne pas inventer de capacité watchOS, notamment pour l'intensité
    haptique ou l'exécution en arrière-plan : vérifier les API et
    documenter les limites.
5.  Ne pas coder le prix de l'achat en dur ; utiliser le prix localisé
    StoreKit.
6.  Ne jamais accorder Pro sur la seule base d'une valeur locale
    persistée.
7.  Ajouter des tests unitaires aux règles métier avant de les connecter
    à l'interface.
8.  À chaque étape, résumer les fichiers modifiés, les décisions prises,
    les tests exécutés et les limites restantes.
9.  Si une décision fonctionnelle ou une contrainte technique importante
    est ambiguë, demander une clarification plutôt que choisir un
    comportement qui change le produit.
10. Garder l'expérience utilisateur simple et adaptée à l'écran de
    l'Apple Watch.

**Résultat attendu :** un métronome watchOS avec un mode Libre gratuit,
deux modes d'entraînement Pro, des options haptiques Pro, et un achat
unique qui débloque l'ensemble des fonctionnalités payantes.
