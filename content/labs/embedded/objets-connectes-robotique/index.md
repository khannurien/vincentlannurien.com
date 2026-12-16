---
draft: false
hide_title: false
math: true

title: "Objets connectés et robotique"
date: "2025-09-05T15:13:37+02:00"
updatedAt: 2026-12-16T20:33:15Z

tags:
  - "UBO"
  - "L3 IFA"
  - "S5"

todo:
  - Node.js -> Deno
  - JavaScript -> TypeScript
  - Calcul déporté
---

## TD 1 : programmation pour Raspberry Pi Pico

### Fonctions du kit de développement du Pico

Une broche GPIO est une entrée ou sortie numérique configurable. Dans le tableau, `pin` désigne son numéro et `value` la valeur à écrire.

| Appel | Opération |
| --- | --- |
| `gpio_init(pin)` | Initialiser la broche |
| `gpio_set_dir(pin, GPIO_IN)` | Configurer la broche en entrée (`GPIO_OUT` pour une sortie) |
| `gpio_put(pin, value)` | Imposer un niveau bas (0) ou haut (1) en sortie |
| `gpio_get(pin)` | Lire le niveau logique de l'entrée |
| `gpio_pull_up(pin)` | Relier la broche au 3,3 V par une résistance interne de tirage |
| `gpio_pull_down(pin)` | Relier la broche à la masse par une résistance interne |
| `sleep_ms(1000)` | Suspendre l'exécution pendant une seconde |
| `stdio_init_all()` | Initialiser les entrées et sorties standard au démarrage |
| `printf("value = %d\n", value)` | Afficher un entier sur la sortie standard |
| `pwm_set_gpio_level(pin, value)` | Régler le niveau de modulation sur une sortie PWM configurée |

La modulation de largeur d'impulsion (PWM) consiste à faire varier la durée du niveau haut à chaque période. Le rapport cyclique est la fraction de la période passée au niveau haut.

### Exercice 1 : Branchements

Compléter le câblage du schéma ci-dessous.

![](./images/Robot_Schema_unwired_breadboard.png)

### Exercice 2 : clignotement d'une LED

Une LED est reliée au GPIO 15 via une résistance.

1. Configurer GPIO 15 comme sortie numérique.
2. Allumer la LED pendant 1 seconde.
3. Éteindre la LED pendant 1 seconde.
4. Répéter indéfiniment.
5. Modifier le programme pour obtenir une fréquence de clignotement de 5 Hz avec un rapport cyclique de 50 %.
6. Modifier ensuite le clignotement pour obtenir 100 ms allumé et 900 ms éteint.
7. Écrire la fonction suivante, qui allume une LED puis l'éteint, chaque phase durant `duration_ms` millisecondes :

    ```cpp
    void blink(uint pin, uint duration_ms);
    ```

### Exercice 3 : Lire un bouton

Un bouton relie GPIO 14 à GND lorsqu'il est appuyé.

1. Configurer GPIO 14 comme entrée.
2. Activer sa résistance interne de tirage vers le 3,3 V (*pull-up*).
3. Lire son état toutes les 100 ms.
4. Afficher l'état brut sur le terminal série sous la forme :

    ```text
    button = 1
    button = 1
    button = 0
    ...
    ```

5. Ajouter une variable booléenne `pressed` qui vaut `true` lorsque le bouton est physiquement appuyé.

Questions :

- Pourquoi utilise-t-on ici une résistance de pull-up ?
- Quelle valeur logique est lue lorsque le bouton est relâché ?
- Quelle valeur logique est lue lorsqu'il est appuyé ?
- Pourquoi `pressed` est-il l'inverse de la valeur retournée par `gpio_get()` ?

### Exercice 4 : commande des moteurs

Le circuit L298N commande ensemble les deux moteurs de chaque côté. Pour chaque paire, deux broches GPIO pilotent un pont en H, circuit qui permet d'inverser le sens du courant.

On suppose les sorties PWM configurées. La commande varie de -255 à +255. Son signe fixe le sens de rotation et sa valeur absolue le niveau de modulation. Une commande nulle correspond à l'arrêt.

1. Écrire la fonction `void controleMoteurs(int vitesseGauche, int vitesseDroite)` telle que :

    ```cpp
    controleMoteurs(255, 255);     // avancer à pleine puissance
    controleMoteurs(128, 128);     // avancer avec un rapport cyclique proche de 50 %
    controleMoteurs(-255, -255);   // reculer à pleine puissance
    controleMoteurs(0, 0);         // arrêt
    ```

    On utilisera les constantes suivantes :

    ```cpp
    #define LEFT_MOTOR_PIN_A   ...
    #define LEFT_MOTOR_PIN_B   ...
    #define RIGHT_MOTOR_PIN_A  ...
    #define RIGHT_MOTOR_PIN_B  ...
    ```

    Pour chaque groupe de moteurs :

    - si la commande est positive, appliquer le PWM sur la broche A et mettre B à 0 ;
    - si la commande est négative, mettre A à 0 et appliquer le PWM sur B ;
    - si la commande est nulle, mettre les deux broches à 0.

2. Qu'est-ce que produit l'appel suivant ?

    ```cpp
    controleMoteurs(200, -200);
    ```

### Exercice 5 : Missions

Utiliser l'interface de commande du cours. Préciser les commandes des roues et leur durée. Pour le virage, indiquer comment étalonner cette durée.

1. Écrire un programme qui fait avancer le robot pendant 1 seconde, puis reculer le robot pendant 1 seconde.
2. Écrire un programme qui fait tourner le robot de 90° vers la gauche.

## TD 2 : comportement autonome avec un correcteur PID

Le correcteur proportionnel, intégral et dérivé (PID) calcule la commande \(u\) à partir de l'erreur \(e\). Dans ce TD, \(e = d_{\text{cible}} - d_{\text{mesurée}}\). Une commande positive doit donc éloigner le robot du mur.

En temps continu, avec les gains \(K_p\), \(K'_i\) et \(K'_d\) :

\[
u(t) = K_p e(t) + K'_i \int_0^t e(\tau) \, d\tau + K'_d \frac{de(t)}{dt}
\]

À période d'échantillonnage fixe \(T\), on pose \(K_i = K'_i T\) et \(K_d = K'_d/T\). À l'indice \(n\), la commande discrète vaut :

\[
u[n] = K_p e[n] + K_i \sum_{k=0}^{n} e[k] + K_d (e[n] - e[n-1])
\]

Identifier la grandeur utilisée par chaque terme et expliquer son effet sur la commande.

### Exercice 1 : composante proportionnelle (P)

Un robot doit maintenir une distance de 10 cm avec un mur lorsqu'il le longe.
Sa distance actuelle au mur est de 6 cm.

1. Que signifie \(e[0]\) ? Calculer sa valeur.
2. Si le gain proportionnel \(K_p = 0.5\), quelle est la correction appliquée ?
3. Recalculer la correction pour \(K_p = 2\). Quel risque entraîne cette augmentation ?

### Exercice 2 : composante intégrale (I)

Le robot reste trop près du mur pendant plusieurs pas de temps.
Aux trois premiers pas de temps : \(e[0] = 4, e[1] = 4, e[2] = 4\).
On garde \(K_p = 0.5\) et on prend un gain intégral \(K_i = 0.1\).

1. Calculer la commande totale \(u[2]\) après 3 mesures (composantes P et I).
2. Quelle est la part due à l'intégrale ?
3. Que se passe-t-il si \(K_i\) est trop grand ?

### Exercice 3 : composante dérivée (D)

Le robot s'éloigne du mur. On poursuit l'exercice 2 :
\(e[2] = 4\), puis \(e[3] = 1\).
On garde \(K_p = 0.5\) et \(K_i = 0.1\), et on prend un gain dérivé \(K_d = 0.2\).

1. Calculer la variation d'erreur \(e[3] - e[2]\).
2. Calculer la correction due à la dérivée.
3. Quelle est la commande totale \(u[3]\) ?

### Exercice 4 : réglage des gains

- Situation A : le robot oscille autour de la distance cible.
- Situation B : le robot corrige trop lentement sa trajectoire.
- Situation C : le robot dépasse systématiquement la distance cible.

1. Pour chaque situation, proposer une hypothèse sur le réglage des gains.
2. Indiquer quel gain modifier et quelle grandeur mesurer pour vérifier cette hypothèse.

## TD 3 : distribution du calcul et étude des compromis

Le robot embarque un Raspberry Pi Pico WH :

- microcontrôleur RP2040 : deux cœurs Cortex-M0+, sans unité de calcul flottant ;
- 264 Kio de SRAM, 2 Mio de mémoire flash ;
- puce radio CYW43439 : Wi-Fi 802.11n dans la bande 2,4 GHz.

Le robot et le téléphone sont connectés à un même point d'accès Wi-Fi. Le téléphone relève l'état du robot (télémétrie) par `GET /api/lines` et envoie les commandes par `POST /api/command`.

### Exercice 1 : temps de calcul et fréquence de lecture

Pour les calculs, on suppose que le télémètre VL53L1X mesure en continu, indépendamment du processeur. Il produit au plus une mesure toutes les 20 ms (**50 Hz**).

- Pico WH cadencé à 125 MHz
- Lecture d'un résultat sur le bus I2C : \~0,5 ms
- Calcul d'un PID en `float` : \~20 µs

1. La boucle de contrôle attend chaque nouvelle mesure, la lit, puis calcule le PID. Quelle est la fréquence maximale de cette boucle ? Quel élément la limite ?
2. Quelle part du temps processeur la lecture et le calcul occupent-ils à cette fréquence ? Citer d'autres tâches du robot qui utilisent le reste.
3. Que se passe-t-il si l'on exécute la boucle à 100 Hz ?
4. Proposer une fréquence raisonnable pour un robot roulant à 0,5 m/s.

### Exercice 2 : occupation mémoire

On veut stocker un historique de 100 erreurs pour calculer un PID discret.

- Pico WH : 264 Kio de SRAM
- Chaque erreur est un `float` (4 octets)

1. Quelle quantité de mémoire est utilisée pour stocker 100 erreurs ? Quelle part de la SRAM cela représente-t-il ?
2. Quelles valeurs le PID discret du TD 2 doit-il réellement conserver d'un pas de temps au suivant ? Combien d'octets faut-il ?
3. On veut garder sur le robot un historique de la télémétrie pour le tracer sur le téléphone. Un échantillon contient `ms` (`uint32_t`), `front_mm`, `side_mm`, `left` et `right` (`int16_t` chacun). À 50 Hz, combien d'octets par seconde faut-il ? Combien de secondes tiennent dans un tampon de 32 Kio ?
4. Proposer une solution pour réduire cette empreinte mémoire sans perdre l'information utile.

### Exercice 3 : énergie et efficacité

Un robot utilise un PID mal réglé qui provoque des oscillations.

- Les moteurs consomment 100 mA en ligne droite
- En cas d'oscillations : consommation moyenne = 150 mA
- Batterie des moteurs = 1000 mAh

1. Quelle est l'autonomie des moteurs avec et sans oscillations ?
2. Quel est le gain en autonomie si le PID est bien réglé ?
3. Quelle stratégie PID permet de réduire les oscillations ?

### Exercice 4 : précision et bruit de mesure

Le robot est immobile face à un mur situé à 200 mm. Le VL53L1X renvoie des distances entières en millimètres.

- Mesures successives : 198, 202, 195, 205, 200
- Distance cible du PID : 200 mm

1. Calculer l'erreur moyenne et l'écart-type des mesures.
2. Calculer les termes \(e[n] - e[n-1]\) du PID pour cette série. Quelle est l'influence du bruit sur le terme dérivé ?
3. Proposer une méthode pour filtrer les mesures avant le calcul du PID. Quel est son coût en latence à 50 Hz ?

### Exercice 5 : latence dans une architecture distribuée

Pour alléger le Pico, on propose de calculer le PID sur le téléphone, dans `robot.js`. Le robot envoie ses mesures dans la télémétrie ; le téléphone calcule la commande et la renvoie par Wi-Fi.

- Capteur VL53L1X : une mesure toutes les 20 ms
- Télémétrie : une ligne toutes les 100 ms (`{"telemetry":100}`)
- Le téléphone lit les lignes en attente par `GET /api/lines` toutes les 100 ms
- Trajet d'une requête ou d'une réponse HTTP sur le Wi-Fi : \~5 ms quand le canal est libre, \~50 ms quand il est encombré
- Calcul du PID dans le navigateur : \~1 ms
- Vitesse du robot : 0,5 m/s

1. Chaque ligne contient la dernière mesure disponible. Pour une mesure transmise, calculer les délais minimal et maximal entre la mesure et la réception de la commande, canal libre. Supposer que les requêtes arrivent au Pico toutes les 100 ms et négliger le traitement sur le Pico.
2. Même question quand le canal est encombré.
3. Quelle distance le robot parcourt-il pendant ces latences ?
4. Pour une mesure transmise de 20 cm, quelle distance reste-t-il pour freiner dans le cas le plus défavorable ?
5. Une salle de TP compte une douzaine de robots, chacun avec son point d'accès 2,4 GHz. Combien de canaux de 20 MHz ne se chevauchent pas dans cette bande ? Quel est l'effet sur la latence ?
6. Proposer une stratégie pour réduire l'effet de cette latence (par exemple en répartissant les calculs entre le Pico et le téléphone).

## TP 1 : Découverte du robot

### Objectifs

- Identifier les composants et vérifier le câblage.
- Compiler et charger un programme sur la carte.
- Piloter le robot par le câble USB.
- Programmer l'arrêt devant un obstacle.

### Matériel

- [ ] Raspberry Pi Pico WH
- [ ] Shield Grove
- [ ] Carte moteur L298N
- [ ] 4x moteurs à courant continu
- [ ] Télémètre à ultrasons Grove
- [ ] Télémètre laser VL53L1X
- [ ] Afficheur 16x2 Grove
- [ ] 2x batteries (une pour les moteurs, une pour le Pico via un abaisseur de tension)
- [ ] Câble micro-USB

Le schéma de câblage est dans `schematics/sketches/Robot_Schema_completed.fzz`.

Vérifier le contenu de la boîte et signaler toute perte ou détérioration aux enseignants. Un inventaire aura lieu à la fin du cycle.

### Environnement de développement

1. Démarrer sous Debian sur un poste du département. Dans Visual Studio Code (VS Code), installer l'extension *Dev Containers*.

   ![](./images/vscode-devcontainers.png)

2. Télécharger le projet depuis Moodle et décompresser l'archive avec `unzip rubo-smol.zip`.
3. Au début de chaque séance, exécuter les commandes suivantes depuis le répertoire contenant le dossier du projet :

   ```sh
   docker
   code rubo-smol/
   ```

4. Dans VS Code, ouvrir la palette de commandes (Ctrl+Maj+P), puis sélectionner *Reopen in Container*. Le conteneur contient le compilateur et les bibliothèques du Pico.

### Vérification du matériel

1. Ouvrir `robot/Config.h`. Le schéma de câblage est en tête de fichier. Vérifier chaque fil sur le robot avant de brancher l'alimentation.

2. Dans le conteneur, compiler le programme du Pico :

   ```sh
   python3 tools/build.py
   ```

3. Brancher la carte en USB, et vérifier qu'elle est bien reconnue :

   ```sh
   python3 tools/pico.py list
   ```

   Puis charger le programme. Il n'est normalement pas nécessaire d'appuyer sur le bouton `BOOTSEL` :

   ```sh
   python3 tools/build.py --flash
   ```

4. Ouvrir la console :

   ```sh
   python3 tools/pico.py console
   ```

   Relever les périphériques détectés au démarrage. Si la mention `ENABLED BUT NOT RESPONDING` apparaît, vérifier le câblage du capteur concerné. Pour quitter la console après les essais, utiliser Ctrl+A puis Ctrl+X.

5. Saisir les commandes suivantes une par une. Les champs `left` et `right` indiquent les commandes des moteurs gauche et droit. Une valeur positive correspond à la marche avant.

   ```json
   {"left": 200, "right": 200}
   {"left": 200, "right": -200}
   {"left": 0, "right": 200}
   ```

   Avec la dernière commande, seules les roues droites doivent avancer. En cas d'inversion, tester chaque côté selon la section "Quand ça ne marche pas" de `DEMARRAGE.md` avant de modifier les broches ou les paramètres `*_MOTOR_REVERSED` dans `Config.h`.

6. Relever, pour chaque moteur, la plus petite commande qui entraîne sa rotation.
7. Approcher la main du capteur avant. Dans les relevés d'état transmis par le robot (télémétrie), suivre la distance `front_mm` en millimètres. La mesure est valide si `front_ok` vaut `true`. Sinon, `front_mm` vaut `-1`.

8. Lire la fonction `enforceSafety()` dans `robot/Robot.h` et les constantes `DEFAULT_DURATION_MS` et `MAX_DURATION_MS` dans `Config.h`.

### Mission 1 : arrêt devant un obstacle

La commande `{"mission":1}` active la surveillance de la distance. Une commande distincte déclenche le mouvement.

1. Dans `robot/Robot.h`, repérer l'ordre des opérations de `Robot::update()` : mise à jour des capteurs, lecture des commandes et appel à `mission()`.
2. Définir `MISSION_NAMES = "obstacle"` et ajouter `case 1: stopAtObstacle(); break;` après `case 0` dans le `switch` de `mission()`.
3. Compléter cette méthode de la classe `Robot` sans boucle d'attente :

   ```cpp
   void stopAtObstacle() {
     if (!front.valid()) return;
     // Quitter la méthode si front.distanceMm() >= 150.
     // Quitter la méthode si aucune roue n'avance.
     // Arrêter le mouvement et signaler sa fin.
   }
   ```

   Lire les commandes signées avec `motors.left()` et `motors.right()`. Reprendre dans `enforceSafety()` les instructions qui arrêtent les roues, annulent l'échéance (`_hasDeadline`) et signalent la fin du mouvement (`done`). Un appel à `drive()` déclencherait un nouveau mouvement.

4. Compiler et charger le programme. Placer le robot sur un support, roues dégagées, puis envoyer dans la console :

   ```json
   {"mission":1}
   {"left":200,"right":200,"duration":3000}
   ```

5. Approcher la main à moins de 150 mm du capteur. Vérifier que les roues s'arrêtent avant 3 s et que la télémétrie contient `"done":true` et `"moving":false`.
6. Maintenir la main en place. Vérifier que `{"left":-150,"right":-150}` permet de reculer.

La commande `{"mission":0}` désactive la mission. La commande `{"stop":true}` désactive la mission et arrête le mouvement sans produire de ligne `done`.

### Questions

1. Que fait le robot si on envoie `{"left":255,"right":255,"duration":60000}` ? Identifier la condition qui limite la durée du mouvement.
2. Que fait le robot si on ferme la console pendant un mouvement ? Pourquoi ?
3. Le fichier `ConfigCheck.h` refuse certaines configurations à la compilation. Provoquer une erreur volontairement (deux périphériques sur la même broche) et lire le message obtenu.
4. Pourquoi la mission 1 laisse-t-elle le robot reculer ? Que ferait un robot au contact du mur si on arrêtait aussi les mouvements en marche arrière ?

## TP 2 : Missions sur le téléphone

Le navigateur du téléphone exécute les missions JavaScript. Pour enchaîner les déplacements, il utilise les relevés d'état du robot (télémétrie), notamment le champ `done` qui signale la fin d'un mouvement.

### Connexion Wi-Fi

1. Dans `robot/Config.h`, régler `RADIO` à `RADIO_WIFI`. Renseigner `WIFI_SSID` et `WIFI_PASSWORD` avec les identifiants du groupe indiqués au tableau. Attribuer un nom au robot dans `ROBOT_NAME`.
2. Charger le programme et lire le message de démarrage par USB :

   ```sh
   python3 tools/build.py --flash
   python3 tools/pico.py console
   ```

3. Relever l'adresse indiquée après `radio :`, puis débrancher le câble. Sur batterie, l'adresse reste affichée jusqu'à la première commande.
4. Connecter le téléphone au point d'accès de la salle et ouvrir cette adresse. Vérifier que le titre correspond à `ROBOT_NAME`.
5. Maintenir ▲, puis relâcher et vérifier l'arrêt. Tester STOP. Activer ensuite `obstacle` et répéter l'essai face à un mur.

### Programmation des missions

1. Dans le conteneur, exécuter `node client/simrobot.js --sans-firmware`, puis ouvrir `http://localhost:8080/` sur l'ordinateur. Ce mode simule une distance proche de 500 mm et des mesures parfois invalides. Pour tester un seuil inférieur à 500 mm, utiliser `node client/simrobot.js --scene obstacle` après avoir arrêté le premier simulateur. Recharger la page après chaque modification du JavaScript.

2. Lire `robot/web/robot.js`. Repérer dans la classe `Robot` les méthodes `drive()`, `stop()` et `waitUntilDone()`, et dans la classe `Mission` les méthodes `forward()`, `repeat()`, `stopWhen()` et `run()`.

3. Lire `robot/web/missions.js`. Compléter `avancer-tourner` et `carre` dans le bloc `TRY THIS`. Ajouter `avancer-obstacle` selon le modèle suivant. Tester les trois missions en simulation.

   ```js
   'avancer-obstacle': ({ speed = 160, duration = 1000, distance = 250 } = {}) =>
     new Mission('avancer-obstacle')
       .forward(speed, duration).repeat(5)
       .stopWhen((t) => t.front_ok && t.front_mm < distance, 'obstacle devant'),
   ```

4. Le programme embarqué contient une copie de `missions.js`. Recompiler et charger ce programme, puis lancer les missions depuis le téléphone. Le journal de la page indique pour chaque étape le temps écoulé entre l'envoi de la commande et le moment où le téléphone a reçu une ligne `done`. Le robot l'envoie lorsque la durée d'un déplacement s'achève ; un `stop` explicite n'en envoie pas.

5. Comparer les deux délais du panneau "État". Le délai "requête" mesure un aller-retour HTTP. Le délai "commande \(\rightarrow\) télémétrie" va de l'envoi d'une commande à la réception du premier relevé portant son numéro (`seq`). Seul le dernier numéro reçu figure dans le relevé. Dans quelles conditions le second délai est-il impossible à mesurer ?

### Questions

1. Maintenir ▲, puis verrouiller le téléphone sans lever le doigt. Mesurer le délai d'arrêt et identifier dans le code les trois conditions susceptibles de provoquer l'arrêt.
2. Dans `stopWhen()`, pourquoi tester `t.front_ok` avant `t.front_mm` ? Que se passe-t-il si on l'oublie ?
3. `Mission.run()` attend une ligne `done` du robot au lieu d'attendre la durée demandée. Qu'est-ce que cela change quand le robot s'arrête plus tôt que prévu ? Pourquoi un arrêt par `{"stop":true}` n'est-il pas signalé de cette manière ?
4. Que devient une mission du téléphone si on verrouille le téléphone pendant qu'elle s'exécute ? Et si le robot sort de la portée du Wi-Fi ? Retrouver dans le code ce qui arrête le robot dans chaque cas.

## TP 3 : interface web de pilotage

### Échanges HTTP

1. Lire l'en-tête de `robot/WebRadio.h`. Une requête `POST /api/command` transmet une commande JSON par ligne. Une requête `GET /api/lines?after=N` renvoie les lignes émises après la ligne N, dans la limite des 16 dernières lignes conservées.
2. Exécuter `node client/simrobot.js` dans le conteneur. Dans un second terminal, envoyer les requêtes suivantes :

   ```sh
   curl -i -d '{"left":200,"right":200}' http://localhost:8080/api/command
   curl -i 'http://localhost:8080/api/lines?after=0'
   ```

3. Relever le code `204 No Content` du `POST` avec l'option `-i`. Dans la réponse au `GET`, relever `X-Last-Line`, numéro de la dernière ligne émise. Répéter le `GET` avec ce numéro pour `after`. Distinguer les numéros de ligne des numéros de commande (`seq`).
4. Ouvrir `http://localhost:8080/`. Dans l'onglet "Réseau" des outils de développement, mesurer l'intervalle entre deux requêtes `lines`, puis entre deux commandes pendant un appui prolongé sur ▲.

### Modification de `robot/web/index.html`

Le téléphone n'a pas accès à Internet pendant le TP. Utiliser uniquement le JavaScript fourni et les fonctions du navigateur. Ajouter les panneaux dans `<div class="wrap">` et le code dans `<script type="module">`.

| Élément du script | Utilisation |
| --- | --- |
| `$('id')` | Accéder à un élément par son identifiant |
| `bot.on(...)` | Traiter les messages reçus ; `message.ms !== undefined` identifie la télémétrie |
| `setInterval(..., 250)` | Actualiser les délais et l'état de la liaison toutes les 250 ms |
| `log(texte)` | Ajouter une ligne au journal |

1. **Distance avant.** Tracer `front_mm` dans un élément `<canvas>` sur les dix dernières secondes, à raison d'un point par ligne de télémétrie. Interrompre la courbe lorsque `front_ok` vaut `false`.
2. **Délais.** Tracer sur une même échelle `bot.latency.request.last` et `bot.latency.loop.last` à chaque appel périodique. Ignorer les valeurs `null`, qui indiquent une absence de mesure.
3. **Mode impulsion.** Ajouter un curseur de durée de 100 à 5 000 ms sur le modèle du curseur "vitesse". Lui attribuer un identifiant distinct et actualiser la valeur affichée. Dans un panneau séparé, associer à chaque bouton un unique appel à `bot.drive(gauche, droite, durée)` lors de l'événement `click`.
4. **Perte de liaison et redémarrage.** Lorsque `bot.connected` vaut `false`, afficher un avertissement et désactiver les boutons de conduite et de mission avec `disabled`. Maintenir STOP actif. Rétablir les commandes à la reconnexion. Dans `bot.on(...)`, signaler séparément la réception de `{restarted: true}`.

### Tracé d'une courbe

L'élément `<canvas>` définit une zone de dessin dont l'origine se situe en haut à gauche. Le code suivant trace deux segments.

```html
<canvas id="essai" width="300" height="150"></canvas>
```

```js
const ctx = $('essai').getContext('2d');
ctx.clearRect(0, 0, 300, 150);   // tout effacer
ctx.beginPath();                 // commencer un nouveau tracé
ctx.moveTo(0, 150);              // fixer le point de départ
ctx.lineTo(150, 30);             // tracer un segment jusqu'à ce point
ctx.lineTo(300, 90);
ctx.strokeStyle = 'green';
ctx.stroke();                    // dessiner le tracé
```

1. Dater chaque point avec `performance.now()` en millisecondes. Conserver les points dans un tableau et retirer ceux de plus de 10 000 ms.
2. Pour un point daté de `t`, calculer `x = (t - maintenant + 10000) * largeur / 10000`. Comme les ordonnées augmentent vers le bas, utiliser `y = hauteur - mm * hauteur / mmMax`, où `mmMax` est la limite supérieure du graphique.
3. Effacer et redessiner la courbe à chaque mise à jour. Utiliser `moveTo()` au premier point valide après une interruption.

### Essais

1. Recharger la page, consulter la console (F12) et tester le format téléphone (Ctrl+Maj+M).
2. Arrêter le simulateur (Ctrl+C), puis le relancer. Vérifier l'état des boutons. Repérer le code qui rétablit les réglages au redémarrage.
3. Tester STOP en simulation avant le chargement avec `python3 tools/build.py --flash`. Une erreur de syntaxe peut désactiver tous les boutons.
4. Sur le robot, répéter trois fois une impulsion de 1 000 ms à la commande 200. Mesurer et comparer les distances parcourues.
5. Éloigner le téléphone du point d'accès. Comparer les variations des deux délais jusqu'à la perte de liaison. Après reconnexion, débrancher puis rebrancher la batterie du Pico et vérifier le signalement du redémarrage.

### Questions

1. Deux téléphones consultent la télémétrie du même robot. Que recevrait le second si chaque lecture supprimait les lignes transmises au premier ?
2. Pendant un appui prolongé, le navigateur envoie une commande de 400 ms toutes les 150 ms. Quel effet cette répétition a-t-elle en cas de perte de liaison ?
3. Si la réponse au `POST` était différée jusqu'à la fin du mouvement, quelles conséquences cela aurait-il sur le pilotage ?
4. Relever dans la sortie de `tools/build.py` la taille de la page en mémoire flash. Quelles opérations faut-il répéter après chaque modification de la page ?

## TP 4 : délai d'arrêt devant un obstacle

Comparer la distance restante après l'arrêt selon que la commande d'arrêt est calculée sur le Pico ou sur le téléphone. Dans les deux cas, le seuil est fixé à 150 mm. Le robot continue d'avancer entre le franchissement du seuil et l'arrêt effectif.

### Préparation

1. Utiliser le robot et le téléphone en Wi-Fi (`RADIO_WIFI`). La simulation locale ne reproduit pas les délais du réseau.
2. Vérifier la présence des missions `obstacle` (TP 1) et `avancer-obstacle` (TP 2). Maintenir la page au premier plan et l'écran allumé pendant les essais.
3. Placer un obstacle plan et fixe face au capteur avant. Tracer une ligne de départ à environ 500 mm de l'obstacle.

### Analyse des délais

1. Dans `robot/Robot.h`, suivre les appels de `Robot::update()` à `mission()` et `stopAtObstacle()`. Repérer le test de la distance et l'instruction d'arrêt.
2. Dans `robot/web/robot.js`, examiner `_poll()`, `Mission.run()` et `stopWhen()`. Retracer les échanges entre la publication de la mesure et la réception de `{"stop":true}` par le Pico.
3. Pour chaque mode, décomposer le délai entre le franchissement du seuil et l'arrêt des roues. Distinguer les attentes communes aux deux modes. Pour chaque opération périodique, estimer l'attente maximale en supposant les mesures valides.

| Réglage                   | Fichier                                   | Valeur | Rôle                                                  |
| ------------------------- | ----------------------------------------- | ------ | ----------------------------------------------------- |
| `MEASUREMENT_INTERVAL_MS` | `robot/UltrasonicSensor.h`                | 60 ms  | temps entre deux mesures du capteur avant             |
| `bot.telemetry(100)`      | `robot/web/robot.js`, dans `Mission.run()` | 100 ms | temps entre deux lignes de télémétrie du robot        |
| `POLL_MS`                 | `robot/web/robot.js`                      | 100 ms | temps entre deux requêtes `GET /api/lines` du téléphone |

### Étalonnage de la vitesse

Les valeurs 120 et 180 sont des commandes de moteur. Pour leur associer une vitesse en mm/s :

1. Tracer deux repères au sol distants de 1 m. Placer le robot 30 cm avant le premier pour permettre l'accélération.
2. Désactiver les missions. Régler "vitesse" à 120 dans le panneau "Conduite". Maintenir ▲ et chronométrer le passage d'un même point du châssis entre les deux repères.
3. Effectuer trois passages à 120, puis trois à 180. Calculer la vitesse moyenne pour chaque commande.

### Mesure de la distance restante

1. Dans "Missions sur le téléphone", régler "durée" à 5 000 ms et "arrêt à" à 150 mm. Pour chaque commande (120 puis 180), effectuer cinq essais par mode en alternant les modes.

   | Mode | Procédure de lancement |
   | --- | --- |
   | Robot | Activer `obstacle` sur le robot, puis lancer `avancer` sur le téléphone. |
   | Téléphone | Appuyer sur STOP pour désactiver `obstacle`. Attendre la mention "aucune" pour la mission du robot, puis lancer `avancer-obstacle`. |

2. Avant chaque essai, replacer le robot sur la ligne de départ et vérifier que la distance affichée dépasse 150 mm. Répéter l'essai en cas de déviation ou de mesure manquante. Si le robot n'atteint pas le seuil en 5 s, rapprocher la ligne et reprendre la série.
3. Mesurer à la règle la distance restante entre la face avant du capteur et l'obstacle. Relever la durée du premier mouvement dans le journal ("vu fini après" ou "obstacle devant après") et les deux délais du panneau "État". Consigner les résultats en millimètres et en millisecondes.

   | Commande | Essai | Mode | Distance | Durée du journal | Requête | Commande \(\rightarrow\) télémétrie |
   | --- | --- | --- | --- | --- | --- | --- |
   | 120 | 1 | Robot | | | | |

### Exploitation des résultats

1. Pour chaque commande et chaque mode, calculer la médiane des distances restantes et leur étendue (maximum moins minimum). Comparer les étendues.
2. Noter \(d_R\) et \(d_T\) les médianes en modes Robot et Téléphone. Pour chaque vitesse mesurée \(v\), estimer le délai supplémentaire en secondes :

   \[
   \Delta t = \frac{d_R - d_T}{v}
   \]

   Quelles hypothèses cette estimation suppose-t-elle sur la vitesse d'approche et la distance de freinage ? Les écarts de distance sont-ils proportionnels aux vitesses mesurées ?

3. Dans `robot/web/robot.js`, modifier uniquement `POLL_MS` de 100 à 300 ms. Recompiler et charger avec `python3 tools/build.py --flash`. Effectuer cinq essais par mode à 180. Comparer les médianes et les étendues à celles de la première série. Rétablir `POLL_MS` à 100 ms et recharger le programme.

### Mission 2 : parcours carré

Programmer `carre` dans `robot/Robot.h` : quatre côtés de 300 mm à la commande 180, chacun suivi d'un quart de tour sur place vers la droite. En l'absence de capteur de rotation des roues, calculer la durée d'un côté en millisecondes avec `SQUARE_SIDE_MM * 1000 / MM_PER_SECOND`. Utiliser la vitesse mesurée à 180.

1. Mémoriser dans `Robot` le segment en cours (côté ou virage) et l'instant où il se termine. À chaque appel de `mission()`, passer au segment suivant lorsque cet instant est dépassé. Ne jamais attendre dans `mission()`.
2. Lancer chaque segment avec `drive()`, pour qu'il ait sa propre échéance.
3. Après le quatrième virage, arrêter les roues et remettre `_mission` à 0.
4. Repartir du premier côté à chaque `{"mission":2}`, y compris après un STOP au milieu du carré.
5. Compléter les noms :

   ```cpp
   static constexpr const char* MISSION_NAMES = "obstacle,carre";
   ```

6. Définir la commande, `SQUARE_SIDE_MM`, `MM_PER_SECOND` et `QUARTER_TURN_MS` dans `Robot.h` avec `#ifndef`, comme `OBSTACLE_STOP_MM`. Indiquer les valeurs mesurées dans `Config.local.h`.
7. Ajuster `QUARTER_TURN_MS` au sol en comparant l'orientation finale à l'orientation initiale.

### Questions

1. Pour chaque délai du panneau "État" et pour la durée du journal, identifier les événements de début et de fin. Lesquels correspondent au franchissement du seuil et à l'arrêt des roues ?
2. Quelles sources de dispersion sont communes aux deux modes ? Lesquelles sont propres au mode Téléphone ?
3. Où placer le calcul de la commande si le délai de réaction doit rester inférieur à 100 ms ? Justifier la réponse et proposer un exemple de tâche moins sensible au délai.
4. D'après les essais à 300 ms, quel effet aurait le calcul sur le téléphone des corrections de direction nécessaires au suivi d'un mur ?
5. Mesurer la distance entre les positions initiale et finale du parcours carré. Refaire la mesure en augmentant de 5 % `QUARTER_TURN_MS`, puis en rétablissant sa valeur et en augmentant de 5 % `MM_PER_SECOND`. Comparer les écarts.

## TP 5 : suivi d'un mur

Comparer deux lois de commande pour maintenir une distance constante au mur gauche. Dans la première, dite "tout ou rien", la correction prend deux valeurs opposées. Dans la seconde, elle est proportionnelle à l'écart de distance, dans les limites imposées aux moteurs.

### Mesure de la distance latérale

1. Monter le télémètre laser VL53L1X sur le flanc gauche, perpendiculaire au sens de marche. Le relier au Pico par quatre fils, comme l'indique la section "Distance sensors" de `Config.h` (SDA sur GP20, SCL sur GP21), et mettre `SIDE_SENSOR_ENABLED` à `true` dans `Config.h`.
2. En mode impulsion (TP 3), avancer par pas de 20 cm le long du mur. Après chaque pas, relever la distance latérale et corriger manuellement la trajectoire.
3. Choisir une distance de consigne `WALL_TARGET_MM` et la conserver pour tous les essais.

### Mission 3 : commande en tout ou rien

1. Dans `robot/Robot.h`, ajouter une méthode à la classe `Robot` et l'appeler depuis le `case 3` de `mission()`. Conserver la numérotation des missions :

   ```cpp
   static constexpr const char* MISSION_NAMES = "obstacle,carre,mur";
   ```

2. Utiliser `side.distanceMm()` uniquement si `side.valid()` vaut `true`. Préciser le comportement retenu en cas de mesure invalide.
3. Calculer la correction `c` sans boucle d'attente. Pour une commande de base `VITESSE` de 150, essayer `c = 40` si le robot est trop loin du mur et `c = -40` s'il est trop près. Une correction positive ralentit les roues gauches et accélère les roues droites :

   ```cpp
   drive(VITESSE - c, VITESSE + c, 200);
   ```

   L'appel à `drive()` fixe une échéance de 200 ms. Pendant le suivi, conserver cette échéance : si `_hasDeadline` vaut `false`, `enforceSafety()` arrête les roues. Réserver `sendTelemetry(true)` à la fin du mouvement.

4. Activer `mur`. Relever la distance latérale en fonction du temps. En présence d'oscillations, estimer leur amplitude par la moitié de l'écart entre deux extrema successifs et leur période par le temps entre deux maxima consécutifs.

### Commande proportionnelle

1. Remplacer la correction à deux valeurs par le calcul suivant :

   ```cpp
   int ecart = side.distanceMm() - WALL_TARGET_MM;   // positif : trop loin du mur
   int c     = ecart * WALL_GAIN_NUM / WALL_GAIN_DEN;
   ```

   Le gain exprime la variation de commande par millimètre d'écart. Avec un gain de 1/3, un écart de 60 mm donne une correction de 20. En arithmétique entière, effectuer la multiplication avant la division pour limiter la perte de précision.

2. Borner la correction pour éviter une inversion du sens de rotation lors d'un écart important. Avec `VITESSE = 150` et une borne de 90, la commande minimale reste égale à 60.

   ```cpp
   if (c >  WALL_MAX_STEER) c =  WALL_MAX_STEER;
   if (c < -WALL_MAX_STEER) c = -WALL_MAX_STEER;
   ```

3. Définir `WALL_TARGET_MM`, `WALL_GAIN_NUM`, `WALL_GAIN_DEN` et `WALL_MAX_STEER` en tête de `Robot.h` selon ce modèle :

   ```cpp
   #ifndef WALL_GAIN_NUM
   #define WALL_GAIN_NUM  1
   #endif
   ```

4. Essayer un gain de 1/3, puis des gains inférieurs et supérieurs. Pour chaque essai, relever l'écart moyen en valeur absolue et les caractéristiques des oscillations éventuelles. Comparer les résultats à ceux de la commande en tout ou rien. Justifier le choix du gain.

### Essais en simulation

1. En l'absence de télémètre, activer `SIDE_SENSOR_ENABLED` dans `Config.h` et dans `Config.local.h` si ce fichier existe. Programmer directement la mission 3.
2. Enregistrer la trajectoire obtenue en tout ou rien :

   ```sh
   python3 tools/sim.py --out sim/tout-ou-rien
   ```

3. Après modification de la mission, superposer les deux trajectoires :

   ```sh
   python3 tools/sim.py --out sim/proportionnel --compare sim/tout-ou-rien.csv
   ```

4. Exploiter les fichiers SVG ou CSV. Pour modifier un gain à la compilation, utiliser par exemple `-D WALL_GAIN_DEN=4` (voir le [guide de simulation](#guide-de-simulation)). Vérifier ensuite les réglages sur le robot.

### Questions

1. Comment évolue la trajectoire en cas de perte de mesure latérale ? Justifier le comportement programmé. En simulation, tester une ouverture avec `--door 2000:2900`.
2. Remplacer temporairement `drive()` par `motors.set()`. Expliquer les arrêts observés à partir de `enforceSafety()`. En simulation, consulter le compteur `safety`.
3. À partir des vitesses et des intervalles entre requêtes du TP 4, estimer la distance parcourue entre deux corrections calculées sur le téléphone. Comparer cette distance à l'écart latéral toléré.

## TP 6 : correcteur proportionnel, intégral et dérivé (PID)

Comparer le suivi de mur du TP 5 à celui d'un correcteur PID. Mesurer l'effet du terme dérivé sur les oscillations et celui du terme intégral sur l'écart moyen à la consigne.

### Calcul de la correction

Au calcul d'indice \(n\), on conserve la convention du TP 5 :

\[
e[n] = d_{\text{mesurée}} - d_{\text{consigne}}
\]

L'erreur est positive lorsque le robot est trop loin du mur. Le signe est inversé par rapport au TD 2 car une correction positive \(u[n]\) oriente ici le robot vers le mur gauche. Les commandes sont `VITESSE - u` à gauche et `VITESSE + u` à droite.

La durée \(\Delta t_n\) entre deux calculs peut varier. En l'exprimant en secondes, la correction avant limitation vaut :

$$
u[n] = K_p\, e[n] + K_i \sum_{k=0}^{n} e[k]\,\Delta t_k + K_d\,\frac{e[n] - e[n-1]}{\Delta t_n}
$$

Pour une période fixe \(T\), les gains discrets du TD 2 correspondent à \(K_i T\) et \(K_d/T\) dans cette notation.

### Mission 4 : programmation

1. Conserver la mission 3 comme référence et ajouter la mission 4 dans `Robot.h` :

   ```cpp
   static constexpr const char* MISSION_NAMES = "obstacle,carre,mur,pid";
   ```

2. Mesurer le temps écoulé avec `nowMs()`. Espacer les calculs d'au moins 50 ms et utiliser la durée effectivement mesurée. À la première mesure valide, initialiser l'erreur précédente et annuler la contribution dérivée.
3. Définir chaque gain sous forme de fraction entière protégée par `#ifndef`, comme au TP 5. Multiplier avant de diviser, car la division entière tronque le résultat.

   | Terme | Grandeur multipliée par le gain | Numérateur et dénominateur |
   | --- | --- | --- |
   | P | Erreur courante (mm) | `PID_KP_NUM`, `PID_KP_DEN` |
   | D | Variation de l'erreur par seconde (mm/s) | `PID_KD_NUM`, `PID_KD_DEN` |
   | I | Somme des erreurs pondérées par la durée (\(\mathrm{mm}\cdot\mathrm{s}\)) | `PID_KI_NUM`, `PID_KI_DEN` |

4. Accumuler les produits de l'erreur par la durée en \(\mathrm{mm}\cdot\mathrm{ms}\). Une erreur de 10 mm pendant 50 ms donne 500 \(\mathrm{mm}\cdot\mathrm{ms}\). Une conversion entière en \(\mathrm{mm}\cdot\mathrm{s}\) à chaque calcul annulerait cette contribution. Convertir la somme lors du calcul du terme I.
5. Limiter la somme à ±1 000 \(\mathrm{mm}\cdot\mathrm{s}\), soit ±1 000 000 \(\mathrm{mm}\cdot\mathrm{ms}\), pour limiter la persistance de la correction après un écart prolongé. Borner la correction totale à ±90 avant de commander les roues.

### Réglage expérimental

Conserver la même vitesse, la même consigne et la même position initiale. Modifier un seul gain à la fois.

1. **Terme proportionnel.** Annuler \(K_d\) et \(K_i\). Augmenter \(K_p\) jusqu'à obtenir des oscillations entretenues, puis essayer la moitié de cette valeur. Relever l'amplitude des oscillations.
2. **Terme dérivé.** Commencer avec \(K_d = 1/8\). Une variation de 2 mm en 50 ms correspond à 40 mm/s et donne une correction de 5. Ajuster le gain et comparer les amplitudes à celles de l'essai précédent.
3. **Terme intégral.** Mesurer l'écart moyen après la phase initiale d'approche. Introduire un faible gain \(K_i\), puis répéter la mesure. À titre d'exemple, avec \(K_i = 1/20\), une erreur de 10 mm maintenue pendant 10 s donne une correction de 5.

### Essais en simulation

1. Activer le capteur latéral comme au TP 5. Comparer les missions 3 et 4 :

   ```sh
   python3 tools/sim.py --mission 3 --duration 30 --out sim/p
   python3 tools/sim.py --mission 4 --duration 30 --out sim/pid --compare sim/p.csv
   ```

2. Pour chaque réglage, utiliser `-D` pour fixer les gains et `--out` pour conserver les résultats sous un nom distinct (voir le [guide de simulation](#guide-de-simulation)). Comparer les courbes avec `--compare`.
3. Pour les essais de 30 s, calculer la moyenne des valeurs valides de `side_mm` sur les 20 dernières secondes, avec et sans terme I. Recommencer avec `-D SIM_LEFT_STRENGTH=1` pour équilibrer les moteurs simulés. Comparer les écarts à la consigne.
4. Pour mesurer le bruit à l'arrêt, exécuter `python3 tools/sim.py --mission 0 --out sim/immobile` et relever les variations de `side_mm` dans `sim/immobile.csv`.

### Questions

1. Sur le robot, relever plusieurs valeurs de \(\Delta t_n\), puis ajouter un `printf` dans la boucle principale. Comparer les intervalles et les trajectoires. En simulation, la boucle s'exécute chaque milliseconde simulée, indépendamment du temps d'affichage.
2. Robot immobile, quelle correction le terme D produit-il pour deux mesures successives différentes ? Utiliser l'intervalle entre les calculs et le gain retenu.
3. Le terme I réduit-il l'écart moyen sur le robot ? Justifier la réponse à partir des mesures. Vérifier sur le matériel les gains déterminés en simulation.
4. Identifier les calculs communs aux missions 3 et 4. Quelles variables faut-il réinitialiser à chaque activation du PID ?

## Guide de simulation

Les deux simulateurs exécutent le programme `robot/Robot.h` sur l'ordinateur. Utiliser `tools/sim.py` pour reproduire une expérience et comparer des trajectoires, ou `client/simrobot.js` pour piloter le robot depuis un navigateur. Exécuter les commandes à la racine du projet, dans le conteneur de développement.

### Choix de la scène

Une scène définit les obstacles et la position initiale du robot. Dans les deux simulateurs, l'option `--scene` permet de la choisir. La dernière colonne indique les commandes initiales de `sim.py` uniquement.

| Scène | Environnement | Distance initiale | Commandes de `sim.py` |
| --- | --- | --- | --- |
| `mur` | Mur rectiligne à gauche | 260 mm à gauche | Mission 3 |
| `patrouille` | Mur à gauche, boîte à 1,5 m et mur transversal à 3,5 m | 260 mm à gauche | Mission 5 |
| `obstacle` | Mur transversal | 800 mm devant | Mission 1, puis marche avant à 200 pendant 3 s |
| `salle` | Pièce de 3 m sur 2,4 m | 1 400 mm devant | Mission 2 |

Vérifier que la mission choisie est définie dans `Robot.h`. Pour le suivi de mur, régler `SIDE_SENSOR_ENABLED` à `true` dans `robot/Config.h` et, le cas échéant, dans `robot/Config.local.h`.

#### Limites du modèle

Le modèle de `tools/sim/stubs/SimWorld.h` tient compte d'une dissymétrie des moteurs, de leur temps de réponse et des erreurs de mesure. Le télémètre avant à ultrasons peut perdre l'écho sur une surface oblique. La portée du télémètre laser gauche est fixée à 1,3 m.

Ces paramètres ne proviennent pas de mesures sur votre robot. Vérifier sur le matériel les distances d'arrêt, les périodes et amplitudes des oscillations ainsi que les réglages du correcteur. Les communications locales ne reproduisent pas les délais du Wi-Fi.

### Simulation d'un scénario

#### Exécution et comparaison

1. Exécuter `python3 tools/sim.py`. Par défaut, la mission 3 s'exécute dans la scène `mur` pendant 20 s au maximum.
2. Ouvrir `sim/run.svg` dans VS Code. Relever les distances mesurées, le cap et les commandes des roues.
3. Pour comparer deux essais, enregistrer le premier sous un nom distinct. Par exemple, pour comparer les missions 3 et 4 des TP 5 et 6 :

   ```sh
   python3 tools/sim.py --mission 3 --out sim/p
   python3 tools/sim.py --mission 4 --compare sim/p.csv
   ```

   Dans `sim/run.svg`, les courbes grises correspondent au premier essai.

#### Lecture des résultats

Le temps indiqué dans les fichiers et les options est compté à partir de la première commande. À cet instant, `nowMs()` vaut déjà 5 000 ms.

| Fichier | Contenu |
| --- | --- |
| `sim/run.svg` | Trajectoire et évolution des grandeurs mesurées |
| `sim/run.csv` | Position, cap, commandes et distances toutes les 10 ms |
| `sim/run.log` | Commandes (`>`), réponses (`<`) et événements (`-`) horodatés |

Dans `mur` et `patrouille`, l'échelle verticale de la trajectoire est agrandie. Lire l'orientation sur la courbe du cap (`heading_deg`). Un angle positif correspond à une rotation vers la gauche.

Comparer les mesures `front_mm` et `side_mm` aux distances de référence en pointillés : distance dans l'axe du capteur avant (`front_wall_mm`) et distance perpendiculaire au mur latéral (`wall_mm`). Un capteur peut détecter un obstacle hors de son axe. Les barres rouges indiquent les mesures manquantes.

#### Arrêt de la simulation

La simulation s'interrompt en cas de contact, d'éloignement du mur au-delà de 3 m dans les scènes de suivi ou d'immobilité pendant 3 s sans événement à venir.

Dans le résumé, `nearest` indique la distance minimale entre le châssis et un mur. `safety` compte les arrêts des roues, y compris ceux déclenchés par la mission. En cas de blocage (`stuck`), vérifier notamment que la mission se termine à chaque appel : les mesures ne changent que lors des appels à `front.update()` ou `side.update()`. La mention `crashed` indique une erreur d'exécution.

#### Paramètres d'un essai

| Option | Effet |
| --- | --- |
| `--mission 4` | Sélectionner la mission 4 au départ |
| `--send 2:'{"stop":true}'` | Envoyer une commande à 2 s ; répéter l'option pour chaque commande |
| `--duration 30` | Limiter la simulation à 30 s |
| `--start 300` | Fixer la distance initiale à 300 mm, du côté indiqué dans le tableau des scènes |
| `--heading 10` | Orienter le robot de 10° vers la gauche au départ |
| `--door 2000:2900` | Créer une ouverture entre 2 m et 2,9 m dans le mur gauche |
| `--remove 10 --place 14` | Retirer de 10 à 14 s la boîte de `patrouille` ou le mur de `obstacle` |
| `--offline 6:8` | Interrompre la liaison de 6 à 8 s |
| `--unplug front:6:7` | Débrancher de 6 à 7 s le capteur avant (`front`) ou latéral (`side`) |
| `--seed 2` | Modifier la suite des erreurs de mesure simulées |
| `--out sim/essai` | Produire les fichiers `sim/essai.svg`, `.csv` et `.log` |
| `--compare sim/essai.csv` | Superposer les courbes de l'essai précédent |
| `-D WALL_GAIN_NUM=2` | Fixer à la compilation une constante dont la définition est protégée par `#ifndef` |

Les options `--mission` et `--send` remplacent les commandes initiales de la scène. Pour tester la mission 1 avec une autre commande de marche avant, préciser les deux commandes :

```sh
python3 tools/sim.py --scene obstacle --send 0:'{"mission":1}' \
  --send 0:'{"left":150,"right":150,"duration":3000}'
```

### Simulation interactive

1. Exécuter `node client/simrobot.js`. La scène par défaut est `salle`.
2. Ouvrir `http://localhost:8080/sim` pour afficher les commandes et la trajectoire, ou `http://localhost:8080/` pour afficher uniquement l'interface du téléphone.
3. Après une modification de `robot/web/`, recharger la page. Après une modification de `Robot.h`, sélectionner "Recompiler Robot.h et redémarrer". En cas d'échec, la version précédente reste en cours d'exécution.
4. Pour répéter un essai sans réinitialiser le programme, sélectionner "Replacer le robot". Les autres commandes permettent de retirer un obstacle ou de débrancher un capteur.
5. Arrêter le simulateur avec Ctrl+C.

En cas de contact, le contour du robot devient rouge et la simulation se poursuit. En mode web, sans requête pendant 1,5 s, le programme arrête les roues.

#### Options de lancement

Les options `--scene`, `--start`, `--heading`, `--door` et `-D` ont le même sens que pour `sim.py`.

| Option | Utilisation |
| --- | --- |
| `--console` | Envoyer des commandes JSON dans le terminal. La liaison reste active tant que la console est ouverte. Ctrl+D ferme la console. |
| `--http-port 8000` | Utiliser le port 8000 au lieu de 8080. |
| `--sans-firmware` | Tester l'interface sans compiler `Robot.h`. La distance simulée reste proche de 500 mm, avec des mesures parfois invalides. Les commandes ne déplacent pas le robot et la vue `/sim` est indisponible. |
