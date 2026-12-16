---
draft: false
hide_title: false

title: "Systèmes à objets répartis - Services web"
date: "2026-01-05T15:13:37+02:00"
updatedAt: 2026-12-16T16:19:21Z

tags:
  - "UBO"
  - "M1 Informatique"
  - "S8"

todo:
  - add final resources (slides, exercises)
  - update figure 1 (add vite http server for client application)
---

![](./images/iot-philips.png)

[Internet of Shit](https://x.com/internetofshit/status/986006653605687296)

## Objectifs

- Développer une application suivant l'architecture trois tiers, s'appuyant sur des communications via HTTP et WebSockets ;
- Comprendre les mécanismes de l'authentification (avec ou sans état) d'un client auprès d'un serveur ;
- S'initier au déploiement d'une application répartie à l'aide d'un *reverse proxy*.

## Vue d'ensemble

![](./images/architecture.png)

## Composants

- Serveur
  - **Runtime** : Node.js 26 <sup>[[doc]](https://nodejs.org/docs/latest-v26.x/api/)</sup>
  - **Langage** : TypeScript <sup>[[doc]](https://www.typescriptlang.org/docs/handbook/intro.html)</sup>
  - **Framework** : Hono <sup>[[doc]](https://hono.dev/docs/)</sup>
- Client
  - **Outillage de développement** : Vite <sup>[[doc]](https://vite.dev/guide/)</sup>
  - **Framework** : React (en TypeScript) <sup>[[doc]](https://react.dev/reference/react)</sup>
  - **Outillage** : React Developer Tools (pour le navigateur) <sup>[[doc]](https://react.dev/learn/react-developer-tools)</sup>
- Infrastructure
  - **Base de données** : SQLite <sup>[[doc]](https://sqlite.org/quickstart.html)</sup>
  - **Reverse proxy** : nginx <sup>[[doc]](https://nginx.org/en/docs/beginners_guide.html)</sup>
  - **Certificats SSL** : mkcert <sup>[[doc]](https://github.com/FiloSottile/mkcert?tab=readme-ov-file#mkcert)</sup>

___

## TP 0 : Préparation de l'environnement

1. Installer [Node.js 26](https://nodejs.org/) avec npm et la commande [sqlite3](https://sqlite.org/download.html).

2. Créer un dépôt Git pour les trois paquets du projet : le serveur (`backend`), le client (`frontend`) et les types communs (`shared`).

    ```sh
    mkdir -p ~/tp_sor/{backend/sql,shared}
    cd ~/tp_sor
    git init
    ```

    Créer le fichier `package.json` à la racine du dépôt. Les *workspaces* permettent de gérer les trois paquets avec une seule installation des dépendances. On créera `frontend` au TP 3.

    ```json
    {
      "private": true,
      "workspaces": ["shared", "backend", "frontend"]
    }
    ```

3. Ouvrir `~/tp_sor` dans VS Code. TypeScript est pris en charge par défaut. Pour le client, on peut installer l'extension `oxc.oxc-vscode`.

> 💡 Si vous n'avez pas l'habitude d'utiliser Git, que vous ne vous sentez pas à l'aise ou que vous avez besoin de revoir certains concepts durant les TP, reportez-vous à l'excellent [Beej's Guide to Git](https://beej.us/guide/bggit/html/split/).
___

## TP 1 : Architecture

> L'application est une **plateforme de sondages en ligne**. Elle permet à des utilisateurs de **créer des sondages** et d'ajouter des **options de réponse**.
> Chaque utilisateur connecté peut voter une fois par sondage, pour une seule option.
> L'application gère également l'**authentification** des utilisateurs et assure la **persistance** des données.
>
> Les acteurs de l'application sont les suivants :
> - Utilisateur authentifié : peut créer des sondages, voter, et consulter les résultats ;
> - Utilisateur invité : peut consulter les sondages et les résultats ;
> - Administrateur : peut aussi modifier et supprimer tout sondage.
>
> Les principales fonctionnalités de l'application peuvent être résumées ainsi :
> - Création de sondages avec : titre, description, date de création, date d'expiration, statut (actif/inactif) ;
> - Ajout d'options à un sondage : texte descriptif ;
> - Vote pour une option de sondage ;
> - Consultation des résultats (nombre de votes par option) ;
> - Gestion des utilisateurs (inscription, authentification).

### Conception de la base de données

1. Reprendre la définition du cas d'usage ci-dessus et proposer un schéma de base de données. Donner la représentation graphique (Modèle Conceptuel de Données) du schéma (utiliser [draw.io](https://app.diagrams.net/)).

2. Écrire le script SQL correspondant au schéma dans un fichier `backend/sql/schema.sql`, et le passer à SQLite pour initialiser la base de données :

    ```sh
    cd ~/tp_sor/backend
    sqlite3 polls.db < sql/schema.sql
    ```

3. Comparer votre schéma au [schéma de référence](./sql/schema.sql). Pour tester l'application avec ce schéma, placer le [jeu de données](./sql/dummy.sql) dans `backend/sql/` et exécuter `sqlite3 polls.db < sql/dummy.sql` sur la base vide. Il contient sept utilisateurs (mot de passe `password`, compte administrateur `admin`) et quatre sondages : deux ouverts, avec et sans date d'expiration, un fermé et un expiré.

### Architecture du serveur

#### Pré-requis

1. Créer `shared/package.json` et un fichier `shared/index.ts` vide :

    ```json
    {
      "name": "@polls/shared",
      "private": true,
      "version": "0.0.0",
      "type": "module",
      "exports": "./index.ts"
    }
    ```

2. Depuis la racine du dépôt, initialiser le serveur et installer ses dépendances :

    ```sh
    cd ~/tp_sor
    npm init -y -w backend
    npm pkg set type=module -w backend
    npm install -w backend hono @hono/node-server '@polls/shared@*'
    npm install -D -w backend typescript @types/node
    npm ls
    ```

    - À quoi correspond chacun des paquets ? Où sont installées les dépendances ?
    - À quoi servent `package.json` et `package-lock.json` ?
    - Créer `backend/main.ts` pour afficher `Hello, World` et l'exécuter avec `node backend/main.ts`.

3. Node.js exécute les fichiers `.ts` en supprimant les annotations de type. Pour vérifier les types séparément avec `tsc`, créer `backend/tsconfig.json` :

    ```json
    {
      "compilerOptions": {
        "target": "esnext",
        "module": "nodenext",
        "types": ["node"],
        "noEmit": true,
        "allowImportingTsExtensions": true,
        "erasableSyntaxOnly": true,
        "verbatimModuleSyntax": true
      }
    }
    ```

    Importer les types avec `import type`. SQLite est intégré à Node.js (`node:sqlite`) et le *middleware* CORS à Hono (`hono/cors`).

#### Déroulé

1. Écrire quatre interfaces TypeScript pour représenter un sondage et ses options :

    - Vue API (`shared/index.ts`) : `Poll` et `PollOption`. Les dates sont des chaînes de caractères au format ISO 8601, car JSON ne dispose pas de type date.
    - Vue base de données (`backend/src/model/db.ts`) : `PollRow` et `PollOptionRow`.

    Les résultats proviennent du compteur `poll_options.vote_count`. Aucune route ne renvoie de vote individuel.

Ci-dessous, le squelette du serveur (`backend/main.ts`). Chaque route renvoie provisoirement le code 501 :

```ts
import { Hono } from "hono";
import { cors } from "hono/cors";
import { serve } from "@hono/node-server";
import { DatabaseSync } from "node:sqlite";

// ---------- Database -----------------------------------

export const db = new DatabaseSync("polls.db");

// ---------- HTTP Router --------------------------------

const app = new Hono();

app.use(cors());

// ---------- Poll Management ----------------------------

// Create a new poll
app.post("/polls", async (c) => {
  // TODO: validate body, create poll
  return c.text("Not implemented", 501);
});

// Get a single poll by ID
app.get("/polls/:pollId", (c) => {
  // TODO: fetch poll from DB
  return c.text("Not implemented", 501);
});

// List all polls
app.get("/polls", (c) => {
  // TODO: return polls list
  return c.text("Not implemented", 501);
});

// Update a poll
app.put("/polls/:pollId", async (c) => {
  // TODO: update poll in DB
  return c.text("Not implemented", 501);
});

// Delete a poll
app.delete("/polls/:pollId", (c) => {
  // TODO: delete poll from DB
  return c.text("Not implemented", 501);
});

// ---------- Voting -------------------------------------

// Upgrade HTTP to WebSocket
app.get("/votes/:pollId", (c) => {
  // TODO: create vote record, increment tally, idempotency
  return c.text("Not implemented", 501);
});

// ---------- Authentication / Users ---------------------

// Register
app.post("/users/register", (c) => {
  // TODO: register user, return token
  return c.text("Not implemented", 501);
});

// Login
app.post("/users/login", (c) => {
  // TODO: authenticate user, return token
  return c.text("Not implemented", 501);
});

// Get user profile
app.get("/users/me", (c) => {
  // TODO: check token validity, return the profile of the logged-in user
  return c.text("Not implemented", 501);
});

// ---------- Application --------------------------------

const HOSTNAME = "localhost";
const PORT = 8000;

if (import.meta.main) {
  serve(
    { fetch: app.fetch, hostname: HOSTNAME, port: PORT },
    () => console.log(`Server listening on http://${HOSTNAME}:${PORT}`),
  );
}

export { app };
```

2. Définir les routes qui seront nécessaires au fonctionnement de l'application. Il s'agit ici, en d'autres termes, de définir l'API de l'application (mais pas encore de programmer son fonctionnement). On peut s'inspirer de ces cinq exemples de routes, qui permettent respectivement de lister des valeurs, récupérer une valeur par son identifiant, ajouter une nouvelle valeur, mettre à jour une valeur et supprimer une valeur :

    ```ts
    // Obtenir la liste des valeurs
    app.get("/values", (c) => c.text("Not implemented", 501));
    // Obtenir une valeur unique
    app.get("/values/:valueId", (c) => c.text("Not implemented", 501));
    // Ajouter une valeur
    app.post("/values", (c) => c.text("Not implemented", 501));
    // Modifier une valeur
    app.put("/values/:valueId", (c) => c.text("Not implemented", 501));
    // Supprimer une valeur
    app.delete("/values/:valueId", (c) => c.text("Not implemented", 501));
    ```

3. Toute route devra retourner une réponse au client. Celle-ci peut contenir la ressource demandée, ou une erreur. Ci-dessous, voici des exemples de réponses de l'API :

    ```json
    { "success": true, "data": [{ "id": "abcd" }] }
    ```

    ```json
    {
      "success": false,
      "error": { "code": "NOT_FOUND", "message": "Requested value not found" }
    }
    ```

    Dans `shared/index.ts`, représenter les erreurs ainsi :

    ```ts
    export type APIErrorCode =
      | "BAD_REQUEST"
      | "FORBIDDEN"
      | "NOT_FOUND"
      | "SERVER_ERROR"
      | "TIMEOUT"
      | "UNAUTHORIZED"
      | "VALIDATION_ERROR";

    export interface APIError {
      code: APIErrorCode;
      message: string;
    }

    export interface APIFailure {
      success: false;
      error: APIError;
      data?: never;
    }
    ```

    Écrire l'interface générique `APISuccess<T>` puis l'union discriminée `APIResponse<T>`. Utiliser des unions de types littéraux plutôt que des `enum`, incompatibles avec l'exécution directe par Node.js.

___

## TP 2 : Développement du serveur

Dans `backend/package.json`, définir les scripts suivants :

```json
{
  "scripts": {
    "dev": "node --env-file-if-exists=.env --watch main.ts",
    "check": "tsc"
  }
}
```

Depuis `backend`, lancer `npm run dev` pour redémarrer le serveur à chaque modification. Exécuter `npm run check` pour vérifier les types.

### Routes

Le routage est le mécanisme principal d'un serveur web. Router une requête utilisateur, c'est la diriger vers la fonction appropriée pour traitement et réponse. Afin d'écrire une route, il nous faut :

- sa *méthode* HTTP : `GET`, `POST`, `PUT`, `DELETE`, etc. ;
- son *chemin* (la partie finale de l'adresse) : par exemple, la route `/polls` sera atteinte à l'adresse `http://localhost:8000/polls` ;
- sa *fonction* associée, c'est-à-dire le code qui sera appelé par le routeur lorsqu'il recevra une requête utilisateur sur cette route.

Hono passe un contexte `c` à la fonction associée à la route. On accède aux paramètres avec `c.req.param()` et au corps JSON avec `await c.req.json()`. La fonction doit retourner une réponse, par exemple :

```ts
app.get("/", (c) => c.text("Hello, world!"));
```

Attention : Hono distingue `/polls` de `/polls/`.

1. Voici quelques exemples de routes qui implantent le comportement de fonctions CRUD du serveur :

    ```ts
    let values: Record<string, number> = { foo: 42, bar: 13.37 };

    // Lister les données
    app.get("/values", (c) => c.json({ success: true, data: values }));

    // Obtenir une valeur
    app.get("/values/:valueId", (c) => {
      const id = c.req.param("valueId");
      if (!Object.hasOwn(values, id)) {
        return c.json({
          success: false,
          error: { code: "NOT_FOUND", message: `Value "${id}" not found` },
        }, 404);
      }
      return c.json({ success: true, data: values[id] });
    });

    // Ajouter des valeurs
    app.post("/values", async (c) => {
      const body = await c.req.json().catch(() => null);
      if (!body || typeof body !== "object" || Array.isArray(body) ||
          !Object.values(body).every(v => typeof v === "number")) {
        return c.json({
          success: false,
          error: { code: "BAD_REQUEST", message: "Invalid request body" },
        }, 400);
      }
      values = { ...values, ...body };
      return c.json({ success: true, data: values }, 201);
    });
    ```

    - Comment modifier une valeur existante ?

    - Comment supprimer une valeur de l'ensemble des données ?

2. Dans notre application, les valeurs manipulées par les routes ne sont pas stockées dans une variable locale mais bien dans une base de données.

    - On récupère un enregistrement unique avec :

      ```ts
      const pollRow = db.prepare(
        `SELECT id, title, description, user_id, created_at, expires_at, is_active
        FROM polls WHERE id = ?;`,
      ).get(pollId);
      ```

    - On récupère une liste d'enregistrements avec :

      ```ts
      const pollOptionRows = db.prepare(
        `SELECT id, poll_id, text, vote_count FROM poll_options WHERE poll_id = ?;`,
      ).all(pollId);
      ```

    Importer `SQLOutputValue` avec `import type { SQLOutputValue } from "node:sqlite"`. Chaque ligne est de type `Record<string, SQLOutputValue>`. Si aucune ligne ne correspond, `get()` retourne `undefined` : traiter ce cas avant la conversion.

    Écrire les fonctions permettant de convertir les enregistrements pour les sondages en base de données vers des objets exploitables dans l'API. Voici les signatures des deux fonctions :

    ```ts
    export function pollOptionRowToApi(row: PollOptionRow): PollOption { }

    export function pollRowToApi(row: PollRow, optionRows: PollOptionRow[]): Poll { }
    ```

    Essayer de passer aux fonctions de conversion les valeurs retournées par la base de données. Avec `npm run check`, on obtient une erreur de type :

    ```text
    TS2345: Argument of type 'Record<string, SQLOutputValue>' is not assignable to parameter of type 'PollRow'.
      Type 'Record<string, SQLOutputValue>' is missing the following properties from type 'PollRow': id, title, description, user_id, and 3 more.
    ```

    Pour les utiliser, il faudra d'abord affiner le type des objets passés en paramètres des fonctions de conversion. Écrire les deux *type guards* suivants :

    ```ts
    export function isPollRow(obj: Record<string, SQLOutputValue>): obj is PollRow {
      return (
        "id" in obj && typeof obj.id === "string" &&
        "title" in obj && typeof obj.title === "string" &&
        "description" in obj && (typeof obj.description === "string" || obj.description === null) &&
        false // À remplacer par les vérifications des autres champs
      );
    }

    export function isPollOptionRow(obj: Record<string, SQLOutputValue>): obj is PollOptionRow {
      return (
        "id" in obj && typeof obj.id === "string" &&
        "poll_id" in obj && typeof obj.poll_id === "string" &&
        false // À remplacer par les vérifications des autres champs
      );
    }
    ```

    Attention : il faudra mettre à jour les interfaces `PollRow` et `PollOptionRow` pour qu'elles acceptent de porter des propriétés supplémentaires arbitraires :

    ```ts
    export interface PollRow {
      // ...
      [key: string]: SQLOutputValue; // Index signature (à ajouter)
    }

    export interface PollOptionRow {
      // ...
      [key: string]: SQLOutputValue; // Index signature (à ajouter)
    }
    ```

3. Coder les fonctions appelées dans les routes de l'API définies lors du TP 1.

    > Seules les routes concernant la gestion des **sondages** sont nécessaires à ce stade : lister les sondages, lister un sondage par son identifiant, créer un sondage, modifier un sondage, supprimer un sondage.
    > Pour créer un sondage, il faudra générer son identifiant et un horodatage à la date de création :

    ```ts
    const pollId = crypto.randomUUID();
    const createdAt = new Date().toISOString();
    ```

    > Une fois que l'on a récupéré les valeurs envoyées par le client, on peut faire l'insertion en base de données :

    ```ts
    // On récupère le corps de la requête utilisateur, en JSON
    const createPollRequest = await c.req.json().catch(() => null);

    // Attention : il faut ici valider les données envoyées par le client...
    db.prepare(
    `INSERT INTO polls (id, title, description, user_id, created_at, expires_at, is_active)
      VALUES (?, ?, ?, ?, ?, ?, ?);`,
    ).run(
      pollId,
      createPollRequest.title,
      createPollRequest.description ?? null,
      null, // TODO: Authentication, cf. TP 5
      createdAt,
      createPollRequest.expiresAt ?? null,
      1,
    );

    // Ensuite, on procède aux insertions pour les options du sondage !
    // À compléter...
    ```

    - Valider la requête avec un *type guard* dans `shared/index.ts`. Exiger au moins deux options de type chaîne. En cas de JSON ou de données invalides, retourner 400.
    - Créer le sondage et ses options dans une seule transaction. Si une insertion échoue, annuler toutes les écritures.
    - Pour `GET /polls`, lire les sondages puis les options en deux requêtes. Regrouper les options par `poll_id` dans une `Map` pour éviter une requête supplémentaire par sondage.
    - Pour `PUT /polls/:pollId`, ne modifier que les champs fournis. Si `options` est présent, il contient la liste complète : modifier le texte des options avec `id`, ajouter celles sans `id` et supprimer les options absentes avec leurs votes (`ON DELETE CASCADE`). Si un identifiant ne correspond à aucune option de ce sondage, annuler toute la transaction et retourner 404.

### Test fonctionnel

1. Avec `curl` :
    - créer un premier sondage et ses options associées ;
    - tester la récupération de la liste des sondages ;
    - tester la récupération d'un sondage par identifiant.

    ```sh
    curl -X POST http://localhost:8000/polls \
      -H "Content-Type: application/json" \
      -d '{"title":"Quand ?","options":["Lundi","Mardi"]}'
    ```

### Architecture

1. Le fichier `main.ts` n'a pas vocation à comprendre l'intégralité de l'application. Découper en modules les fonctionnalités principales :
    - Le *modèle* : les interfaces écrites pour le système de types de l'application ;
    - Les *routes* : le comportement de l'application en réponse aux requêtes utilisateur.

    Pour les routes, on peut définir un routeur par fichier :

    ```ts
    // src/routes/polls.ts
    import { Hono } from "hono";
    const router = new Hono();
    // Chemins relatifs au préfixe : "/" et "/:pollId"
    // ...
    export default router;
    ```

    Et l'importer tel que :

    ```ts
    // main.ts
    import pollsRouter from "./src/routes/polls.ts";
    // ...
    const app = new Hono();
    app.route("/polls", pollsRouter);
    // ...
    ```

2. Importer les modules dans `main.ts`.

3. Pour éviter de répéter le traitement des erreurs, lever une `APIException` dans les routes en cas d'erreur prévue. Définir cette classe dans `src/model/interfaces.ts` :

    ```ts
    import type { APIErrorCode } from "@polls/shared";
    import type { ContentfulStatusCode } from "hono/utils/http-status";

    export class APIException extends Error {
      readonly code: APIErrorCode;
      readonly status: ContentfulStatusCode;

      constructor(code: APIErrorCode, status: ContentfulStatusCode, message: string) {
        super(message);
        this.code = code;
        this.status = status;
      }
    }
    ```

    Hono intercepte les erreurs des routes avant qu'elles ne remontent aux *middlewares* précédents. Définir le gestionnaire commun dans `src/middleware/error.ts` :

    ```ts
    import type { Context } from "hono";

    import type { APIFailure } from "@polls/shared";

    import { APIException } from "../model/interfaces.ts";

    export function errorHandler(err: Error, c: Context) {
      if (err instanceof APIException) {
        const responseBody: APIFailure = {
          success: false,
          error: {
            code: err.code,
            message: err.message,
          },
        };

        return c.json(responseBody, err.status);
      }

      console.error(err);

      const responseBody: APIFailure = {
        success: false,
        error: {
          code: "SERVER_ERROR",
          message: "Unexpected server error",
        },
      };

      return c.json(responseBody, 500);
    }
    ```

    Dans `main.ts`, enregistrer ce gestionnaire pour toutes les routes :

    ```ts
    import { errorHandler } from "./src/middleware/error.ts";
    app.onError(errorHandler);
    ```

___

## TP 3 : Client React

### Pré-requis

1. Installation du *bundler* Vite et initialisation du projet :

    ```sh
    cd ~/tp_sor
    npm create vite@latest frontend -- --template react-ts
    ```

2. Observer les scripts de `frontend/package.json` : `dev`, `build` (vérification des types puis compilation), `lint` (oxlint) et `preview`.

3. Installer les dépendances et lancer le serveur de développement :

    ```sh
    npm install -w frontend react-router '@polls/shared@*'
    cd frontend
    npm run dev
    ```

### Déroulé

Le fichier `src/main.tsx` indique le point d'entrée de l'application :

```tsx
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import App from "./App.tsx";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
```

> Le mode strict (`StrictMode`) active un [ensemble de comportements](https://react.dev/reference/react/StrictMode) utiles en phase de développement de l'application :
> - chaque composant sera rendu *une fois de plus que nécessaire* : cela permet de vérifier l'*idempotence* d'un composant (étant données les mêmes entrées, un composant doit toujours retourner la même sortie). En d'autres termes, cela permet de détecter les effets de bord indésirables dans un composant *impur*, c'est-à-dire un composant qui produirait des modifications en-dehors de son état local (telles que muter les valeurs passées en entrée) ;
> - chaque composant exécutera ses `Effects` *une fois de plus que nécessaire* : cela permet de détecter des bugs causés par un nettoyage manquant de l'état du composant, tels que des connexions qui resteraient ouvertes, provoquant des fuites mémoire ;
> - chaque composant exécutera ses *callbacks* `ref` *une fois de plus que nécessaire* : cela permet de détecter des bugs provenant d'une incohérence entre les références et le DOM réel ; par exemple, un accès à un élément supprimé dans le DOM de la page.
>
> Avec ce mode activé, on verra donc des requêtes HTTP en double dans les journaux, des connexions/déconnexions supplémentaires aux WebSockets, etc.

On va définir le composant `App` comme étant un routeur React. C'est un outil qui permet de gérer la navigation dans une application à page unique (*SPA*, *Single-Page Application*) en associant des URL à des composants :
- chaque chemin d'URL correspond à un composant React affiché ;
- le routeur écoute les changements d'URL et se charge du rendu du composant correspondant sans recharger la page ;

Il permet par ailleurs de gérer les paramètres d'URL, les redirections, les protections de route, etc.

1. Mettre en place le routeur à la racine de l'application (`App.tsx`). Voici un point de départ pour créer deux routes :
    - à la racine, on affiche l'index de l'application (`src/pages/index.tsx`) ;
    - au chemin `"/polls/:selectedPoll"`, on affiche un sondage sélectionné.

    ```tsx
    import { BrowserRouter, Route, Routes } from "react-router";

    import Index from "./pages/index.tsx";
    import Poll from "./pages/Poll.tsx";
    import "./App.css";

    function App() {
      return (
        <BrowserRouter>
          <Routes>
            <Route path="/" element={<Index />} />
            <Route path="/polls/:selectedPoll" element={<Poll />} />
          </Routes>
        </BrowserRouter>
      );
    }

    export default App;

    ```

2. Définir les adresses de l'API et du serveur WebSocket dans `src/config/api.ts` :

    ```ts
    // TypeScript triple-slash directive
    // include type declarations from the package vite/client
    /// <reference types="vite/client" />

    const apiProtocol = import.meta.env.VITE_API_PROTOCOL || "http";
    const wsProtocol = import.meta.env.VITE_WS_PROTOCOL || "ws";
    const serverHost = import.meta.env.VITE_SERVER_HOST || "localhost";
    const serverPort = import.meta.env.VITE_SERVER_PORT || "8000";

    export const API_URL = `${apiProtocol}://${serverHost}:${serverPort}`;
    export const WS_URL = `${wsProtocol}://${serverHost}:${serverPort}`;
    ```

    Créer le composant `Index` (`src/pages/index.tsx`), dans lequel on affichera la liste des sondages :
    1. Utiliser `useState` pour initialiser la liste des sondages (elle sera toujours vide avant la première requête vers le serveur) et définir la fonction de mise à jour de l'état du composant ;
    2. Utiliser `useEffect` pour émetttre la requête HTTP nécessaire à récupérer les sondages depuis l'API et la passer à la fonction de mise à jour de l'état :

        ```tsx
        import { useEffect, useState } from "react";
        import type { Poll } from "@polls/shared";
        import { API_URL } from "../config/api.ts";

        export default function Index() {
          const [polls, setPolls] = useState<Poll[]>([]);

          useEffect(() => {
            (async () => {
              const response = await fetch(`${API_URL}/polls`);
              // À compléter : vérifier la réponse et appeler setPolls
            })();
          }, []);

          return <main>{/* À compléter */}</main>;
        }
        ```

        Voici deux exemples de fonctionnement de l'API `fetch` pour :
        - une requête `GET` :

          ```ts
          const response = await fetch(url);
          ```
        
        - une requête `POST` :

          ```ts
          const response = await fetch(url, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ title: "Quand ?", options: ["Lundi", "Mardi"] }),
          });
          ```

        Observer le type de `response`. Observer aussi la hiérachie des interfaces. De quelles propriétés et méthodes fournies par cet objet peut-on se servir pour la récupération des données, leur affichage, et le traitement des erreurs ?

    3. Utiliser le style de programmation fonctionnel pour *mapper* chaque sondage à un item de liste (`<li>`) dans la définition du composant :

        ```tsx
        return (
          <main id="content">
            <h1>📊 Real-time polls</h1>
            <p>Click on a poll below to participate.</p>

            <ul>
              {polls.map(
                // À compléter
                // ...
              )}
            </ul>
          </main>
        );
        ```

3. Créer le composant `Poll` (`src/pages/Poll.tsx`) dans lequel on affichera et interagira avec le sondage sélectionné :
    - Importer les types et les *type guards* communs depuis `@polls/shared`. Le paquet regroupe les données échangées en JSON (sondages, requêtes, réponses, messages WebSocket et utilisateurs). Les types des lignes SQL et `APIException` restent côté serveur ; les types propres au client, comme `ActionResult`, restent dans `src/model.ts`.
    - Dans le composant :
      1. récupérer l'identifiant du sondage sélectionné *via* le routeur avec `useParams` :

          ```tsx
          const { selectedPoll } = useParams();
          ```

      2. récupérer, *via* `useEffect`, les valeurs depuis l'API avec `fetch` ;
      3. vérifier leur type avec un *type guard* ;
      4. les afficher dans le code HTML retourné par le composant.

4. Adapter l'affichage du composant aux situations suivantes :
    - le sondage courant n'est pas encore chargé ;
    - le serveur ne répond pas ;
    - le sondage demandé n'existe pas.

    Pour simplifier le code du client, notamment en matière de gestion des dépendances (les effets sont déclenchés lors d'un changement d'état des variables dont ils dépendent), on peut utiliser le *pattern* suivant pour définir l'état d'un sondage :

      ```tsx
      import { useEffect, useState } from "react";
      import { useParams } from "react-router";
      import type { Poll as PollData } from "@polls/shared";
      import { API_URL } from "../config/api.ts";

      type PollState =
        | { status: "loading" }
        | { status: "error"; error: string }
        | { status: "loaded"; poll: PollData };

      export default function Poll() {
        const { selectedPoll } = useParams();

        const [pollState, setPollState] = useState<PollState>({ status: "loading" });

        useEffect(() => {
          if (!selectedPoll) return;

          (async () => {
            try {
              const resp = await fetch(`${API_URL}/polls/${selectedPoll}`);
              if (!resp.ok) {
                const json = await resp.json();
                throw new Error(json.error?.message || `HTTP ${resp.status}`);
              }

              const json = await resp.json();
              // Attention : il faut valider les données reçues
              setPollState({ status: "loaded", poll: json.data });
            } catch (err) {
              setPollState({
                status: "error",
                error: err instanceof Error ? err.message : "Failed to load poll",
              });
            }
          })();
        }, [selectedPoll]);

        if (pollState.status === "loading") return <p>Loading poll...</p>;
        if (pollState.status === "error") return <p>{pollState.error}</p>;
        return <h1>{pollState.poll.title}</h1>;
      }
      ```

    Extraire les affichages communs dans `src/components/Loading.tsx` et `src/components/ErrorMessage.tsx`. Utiliser `<Loading what="poll" />` et `<ErrorMessage message={pollState.error} />` dans les pages concernées.

    Bien sûr, à ce stade on étudie un système "distribué" composé d'un serveur et d'un client déployés sur la même machine. La latence est donc virtuellement inexistante, de même que les pertes de connexion. Pour mieux visualiser ces phénomènes côté client, on peut ajouter au serveur un *middleware* qui provoque des délais et des erreurs aléatoirement :

      ```ts
      import { randomInt } from "node:crypto";

      import type { Context, Next } from "hono";

      import { APIException } from "../model/interfaces.ts";

      function delay(ms: number): Promise<void> {
        return new Promise(resolve => setTimeout(resolve, ms));
      }

      export async function entropyMiddleware(_c: Context, next: Next) {
        const d10 = randomInt(0, 10);

        if (d10 === 9) {
          throw new APIException("SERVER_ERROR", 500, "Entropy error :-)");
        }

        if (d10 >= 3 && d10 < 9) {
          const timeout = randomInt(0, 5);

          await delay(timeout * 1000);
        }

        await next();
      }
      ```

    Dans `backend/main.ts`, ajouter ce *middleware* avant les routes :

    ```ts
    app.use(entropyMiddleware);
    ```

---

## TP 4 : Mécanisme de vote en direct

On propose d'utiliser l'API WebSocket pour ouvrir un canal de communication bidirectionnelle entre les applications serveur et client.

Côté serveur, utiliser `upgradeWebSocket` de `@hono/node-server` et le paquet `ws`. Depuis la racine du dépôt :

```sh
npm install -w backend ws
npm install -D -w backend @types/ws
```

Dans `backend/main.ts`, adapter l'appel à `serve` :

```ts
import { WebSocketServer } from "ws";

serve({
  fetch: app.fetch, hostname: HOSTNAME, port: PORT,
  websocket: { server: new WebSocketServer({ noServer: true }) },
});
```

### Interfaces

{{< flex columns="6, 3" >}}

Définir quatre types de messages dans `shared/index.ts` :
- l'envoi d'un vote (`VoteCastMessage`) : envoyé par le client au serveur lors d'un vote de l'utilisateur ;
- l'accusé de réception (`VoteAckMessage`) : retourné par le serveur au client lorsque son vote a été traité. Il peut comporter une erreur ;
- la mise à jour du compteur d'une option (`VotesUpdateMessage`), diffusée à tous les clients connectés au sondage ;
- la liste des options avec leurs compteurs (`VotesSnapshotMessage`), envoyée à chaque client à l'ouverture de sa connexion.

---

![](./images/websocket-tp.png)

{{< /flex >}}

```ts
/**
 * WebSockets
 */

// Requête : vote de l'utilisateur
export interface VoteCastMessage {
  type: "vote_cast";
  pollId: string;
  optionId: string;
  // Le jeton sera ajouté au TP 5.
}

// Réponse : accusé de réception
export interface VoteAckMessageFailure {
  type: "vote_ack";
  pollId?: string;
  optionId?: string;
  success: false;
  error: APIError;
}

export interface VoteAckMessageSuccess {
  type: "vote_ack";
  pollId: string;
  optionId: string;
  success: true;
  error?: never;
}

export type VoteAckMessage = VoteAckMessageFailure | VoteAckMessageSuccess;

// Diffusion : compteurs de votes
export interface VotesUpdateMessage {
  type: "votes_update";
  pollId: string;
  optionId: string;
  voteCount: number;
}

export interface VotesSnapshotMessage {
  type: "votes_snapshot";
  pollId: string;
  options: PollOption[];
}
```

Ces messages peuvent être sérialisés sous forme de chaînes de caractères pour être communiqués sur un WebSocket :

```ts
// Envoi (sérialisation)
const objSrc: VoteCastMessage = {
  type: "vote_cast",
  pollId: "foo",
  optionId: "bar",
};
const str = JSON.stringify(objSrc);

// Réception (désérialisation)
const objDst = JSON.parse(str);
```

### Côté serveur

1. On commence par ajouter une route pour la gestion des votes (`src/routes/votes.ts`, montée avec `app.route("/votes", votesRouter)` dans `main.ts`). La route inclut l'identifiant du sondage, car les clients s'abonnent à un canal *par sondage*. Cela permet de recevoir les mises à jour du nombre de votes pour toutes les options d'un sondage. L'API WebSocket est événementielle : on définit des *callbacks* à exécuter lors de la connexion, de la réception d'un message, de la déconnexion ainsi que de la réception d'une erreur.

    ```ts
    import { Hono } from "hono";
    import { upgradeWebSocket } from "@hono/node-server";
    import { APIException } from "../model/interfaces.ts";

    const router = new Hono();
    router.get("/:pollId", (c) => {
      const pollId = c.req.param("pollId");
      if (c.req.header("Upgrade") !== "websocket") {
        throw new APIException("BAD_REQUEST", 400, "WebSocket required");
      }

      return upgradeWebSocket(c, {
        onOpen: (_event, ws) => { /* S'abonner au sondage et envoyer les compteurs */ },
        onMessage: (event, ws) => { /* Décoder et valider le message */ },
        onClose: (_event, ws) => { /* Se désabonner */ },
        onError: (event, ws) => { /* À compléter */ },
      });
    });
    export default router;
    ```

    Dans `onMessage`, décoder `JSON.parse(String(event.data))` puis vérifier le résultat avec un *type guard* `isVoteCastMessage` défini dans `shared/index.ts`. Appeler `sendError` avec `BAD_REQUEST` pour un JSON invalide ou `VALIDATION_ERROR` pour un message mal formé. Dans ces cas, `pollId` et `optionId` peuvent manquer dans l'accusé de réception.

2. Pour garder le code de la route succinct, on délègue la gestion des WebSockets à un service (`services/vote-service.ts`). Celui-ci stocke l'ensemble des connexions ouvertes dans une `Map`, pour diffuser à tous les clients connectés à un sondage donné les messages de mise à jour. Les fonctionnalités du service sont données telles que :
    - la fonction `handleVoteMessage` est appelée lors de la réception d'un message de type `vote_cast`. Elle appelle la fonction `castVote` qui interagit avec la base de données ;
    - la fonction `broadcast` est appelée pour diffuser les messages de mise à jour des compteurs de votes ;
    - les fonctions `subscribe` et `unsubscribe` maintiennent la `Map` des connexions en cours ;
    - à chaque ouverture, `sendSnapshot` envoie au nouveau client les options et leurs compteurs.

    Dans `castVote`, enregistrer le vote et incrémenter le compteur dans une même transaction. Refuser les votes sur les sondages fermés ou expirés (`FORBIDDEN`, 403).

    ```ts
    import type { WSContext } from "hono/ws";
    import type { VoteCastMessage, VotesUpdateMessage } from "@polls/shared";
    import type { APIException } from "../model/interfaces.ts";

    // Poll ID vers liste de WebSockets uniques
    const subscriptions = new Map<string, Set<WSContext>>();

    // Fonction d'écriture d'un vote en base de données
    // Retourne le compteur de votes mis à jour pour l'option choisie
    function castVote(
      pollId: string,
      optionId: string,
    ): number {
      // ...
    }

    // Ajout d'un client à la liste des WebSockets ouverts pour un sondage donné
    export function subscribe(ws: WSContext, pollId: string): void {
      // ...
    }

    // Retrait d'un client à la liste des WebSockets ouverts pour un sondage donné
    export function unsubscribe(ws: WSContext, pollId: string): void {
      // ...
    }

    // Fonction appelée à la réception d'un message `vote_cast` sur un WebSocket
    // Retourne un message `vote_ack` au client responsable du vote
    // Appelle `broadcast` pour diffuser un message `votes_update` à tous les clients connectés à un sondage donné
    export function handleVoteMessage(
      ws: WSContext,
      msg: VoteCastMessage,
    ): void {
      // ...
    }

    // Diffuse un message `votes_update` à tous les clients connectés à un sondage donné
    export function broadcast(pollId: string, message: VotesUpdateMessage): void {
      // ...
    }

    // Fonction utilisée pour retourner un message d'erreur au client
    export function sendError(ws: WSContext, exception: APIException): void {
      ws.send(JSON.stringify({
        type: "vote_ack",
        success: false,
        error: {
          code: exception.code,
          message: exception.message,
        },
      }));
    }
    ```

### Côté client

1. Dans le composant `Poll`, ouvrir le WebSocket une fois le sondage chargé. Fermer la connexion dans la fonction de nettoyage retournée par `useEffect`.

    Dans `Poll.tsx`, importer `useCallback` depuis `react` et les types de messages depuis `@polls/shared`. Définir les fonctions suivantes dans le composant, avant tout retour conditionnel :

    ```ts
    const [voteError, setVoteError] = useState<string | null>(null);

    const handleSnapshot = useCallback((msg: VotesSnapshotMessage) => {
      setPollState(prev => prev.status === "loaded"
        ? { ...prev, poll: { ...prev.poll, options: msg.options } }
        : prev);
    }, []);

    // Mise à jour d'une option
    const handleUpdate = useCallback((update: VotesUpdateMessage) => {
      setPollState((prev) => {
        if (prev.status !== "loaded") return prev;

        return {
          ...prev,
          poll: {
            ...prev.poll,
            options: prev.poll.options.map((opt) =>
              opt.id === update.optionId
                ? { ...opt, voteCount: update.voteCount }
                : opt
            ),
          },
        };
      });
    }, []);

    // On définit la fonction à exécuter à la réception d'un accusé de réception `vote_ack`
    const handleAck = useCallback((ack: VoteAckMessage) => {
      if (!ack.success) {
        setVoteError(ack.error.message);
      }
    }, []);

    // Ouvrir la connexion une fois le sondage chargé
    const pollId = pollState.status === "loaded" ? pollState.poll.id : undefined;
    const { vote } = useVoteSocket(pollId, {
      onSnapshot: handleSnapshot,
      onUpdate: handleUpdate,
      onAck: handleAck,
    });
    ```

2. Définir le *hook* `hooks/useVoteSocket.ts`. Une référence (`useRef`) permet d'accéder au WebSocket courant. Associer chaque type de message à sa fonction de traitement :

    ```ts
    import { useEffect, useRef } from "react";

    import type { VoteAckMessage, VotesUpdateMessage, VotesSnapshotMessage } from "@polls/shared";

    import { WS_URL } from "../config/api.ts";

    export function useVoteSocket(
      pollId: string | undefined,
      {
        onUpdate,
        onAck,
        onSnapshot,
      }: {
        onUpdate?: (msg: VotesUpdateMessage) => void;
        onAck?: (msg: VoteAckMessage) => void;
        onSnapshot?: (msg: VotesSnapshotMessage) => void;
      },
    ) {
      // Le hook maintient une référence au WebSocket courant
      const socketRef = useRef<WebSocket | null>(null);

      useEffect(() => {
        if (!pollId) return;

        // On ouvre un WebSocket sur le canal du sondage courant
        const ws = new WebSocket(`${WS_URL}/votes/${pollId}`);
        socketRef.current = ws;

        // Événement : lors de la réception d'un message, on exécute la fonction appropriée en fonction de son type
        ws.onmessage = (e) => {
          const msg = JSON.parse(e.data);

          if (msg.type === "votes_snapshot" && onSnapshot) {
            onSnapshot(msg);
          }

          if (msg.type === "votes_update" && onUpdate) {
            onUpdate(msg);
          }

          if (msg.type === "vote_ack" && onAck) {
            onAck(msg);
          }
        };

        // Fonction de nettoyage exécutée au démontage du composant :
        // On déconnecte le client du WebSocket
        return () => {
          ws.close();
          socketRef.current = null;
        };
      }, [pollId, onUpdate, onAck, onSnapshot]); // Dépendances de l'effet

      // Fonction retournée par le hook : envoi d'un vote
      // Envoi par le client d'un message `vote_cast` au serveur
      const vote = (optionId: string) => {
        // On récupère le WebSocket courant
        const ws = socketRef.current;

        if (!ws || ws.readyState !== WebSocket.OPEN) {
          return { success: false, error: "Not connected" };
        }

        // On envoie le message sur le WebSocket
        ws.send(
          JSON.stringify({
            type: "vote_cast",
            pollId,
            optionId,
          }),
        );

        return { success: true };
      };

      // Le hook retourne une fonction `vote` que l'on appelle dans le composant pour envoyer un message `vote_cast`
      return { vote };
    }
    ```

3. En cas de perte de connexion, rouvrir le WebSocket après deux secondes. Lors du nettoyage de l'effet, annuler la reconnexion et ignorer le `onclose` de l'ancienne connexion : en mode strict, une autre connexion peut déjà être ouverte.

    Comment `votes_snapshot` permet-il de récupérer les votes manqués pendant une déconnexion ? Dans quel autre cas peut-on manquer des votes entre la requête HTTP et l'ouverture du WebSocket ?

___

## TP 5 : Authentification

### Fonctionnement général

{{< flex columns="6, 4" >}}

Dans ce TP, nous allons ajouter à notre application la gestion des utilisateurs et de leur authentification. Il sera possible d'empêcher l'accès à certaines fonctionnalités aux utilisateurs qui ne seraient pas connectés.

Pour cela, on utilisera un mécanisme de jeton de connexion, *JWT* (pour *JSON Web Tokens*). Il est dit *sans état*, c'est-à-dire que le serveur ne maintient pas de session en mémoire : le client doit authentifier chacune de ses requêtes en y joignant un jeton valide, généré par le serveur pour une période de validité donnée.

---

![](./images/authentication-tp.png)

{{< /flex >}}

1. Lors d'une connexion de l'utilisateur (*login*), le serveur vérifie les identifiants transmis par l'utilisateur, puis crée et signe cryptographiquement un jeton. Il le retourne au client.

    Un jeton comporte trois parties : l'en-tête, le corps (*payload*) et la signature. Avec HS256, on calcule cette signature avec HMAC-SHA-256 et un secret partagé, sur l'en-tête et le corps encodés en base64url et séparés par un point. Leur contenu reste lisible.

2. Le client ajoute le jeton à l'en-tête `Authorization` des requêtes HTTP protégées.

3. Le serveur vérifie la signature avec le même secret et contrôle la date d'expiration du jeton.

4. Le client est alors *authentifié*, et peut recevoir l'autorisation d'accéder à la ressource demandée.

Voici un exemple de requête de connexion émise avec `curl` :

```sh
curl -X POST http://localhost:8000/users/login \
  -H "Content-Type: application/json" \
  -d '{
    "username": "testuser",
    "password": "SecurePass123!"
  }'
```

La réponse du serveur doit comporter le token généré pour l'utilisateur :

```json
{
  "success": true,
  "data": {
    "token":"eyJhbGciOiJIUzI1NiJ9.eyJ1c2VySWQiOiIxMTgwZjM4Mi1lMGU4LTQyY2MtODMxNi1jN2FhNGU2N2ExYzMiLCJ1c2VybmFtZSI6InRlc3R1c2VyIiwiaXNBZG1pbiI6ZmFsc2UsImV4cCI6MTc3MTI2OTE3N30.dXG1iSse5fJ1z7KaBGXOo3M6fyNuf-0oo1LVQJpChAY",
    "user": {
      "id": "1180f382-e0e8-42cc-8316-c7aa4e67a1c3",
      "username": "testuser",
      "isAdmin": false,
      "createdAt": "2026-02-12T12:52:05.324Z"
    }
  }
}
```

Pour authentifier ses requêtes, le client y adjoint son jeton dans un en-tête *Authorization*. Le jeton est précédé du mot-clef *Bearer* :

```sh
TOKEN="..." # Jeton reçu à la connexion
curl http://localhost:8000/users/me -H "Authorization: Bearer $TOKEN"
```

Après l'avoir décodé, voici ce que retrouve le serveur dans ce jeton :

![](./images/jwt-decoded.png)

[JWT Debugger](https://www.jwt.io/)

### Structures de données

On commence par détailler l'ensemble des structures de données que l'on va manipuler, aussi bien côté serveur et que côté client, pour la fonctionnalité d'authentification.

Voici les interfaces partagées entre le serveur et le client (`shared/index.ts`) :

- `User` : un utilisateur (côté serveur, il faut aussi son pendant base de données, `UserRow`) ;
- `LoginUserRequest` : *Data Transfer Object* (*DTO*) qui contient les informations requises pour une connexion utilisateur ;
- `RegisterUserRequest` : *DTO* qui contient les informations requises pour l'enregistrement d'un nouvel utilisateur ;
- `AuthResponse` : réponse du serveur en cas d'authentification réussie ; comporte une structure `User` ainsi qu'un jeton *JWT*.

Côté serveur uniquement :

- `StoredUser` : utilisateur avec le condensat du mot de passe. Écrire `withoutPassword()` pour retourner un `User` sans `passwordHash` dans toutes les réponses ;
- `AuthPayload` : le contenu décodé du jeton, signé cryptographiquement. On y retrouve l'identifiant unique de l'utilisateur, son nom, son niveau de permissions ainsi qu'un champ `exp` donnant la date d'expiration du jeton.

```ts
/**
 * Authentification
 */

export interface User {
  id: string;
  username: string;
  isAdmin: boolean;
  createdAt: string;
}

export interface LoginUserRequest {
  username: string;
  password: string;
}

export interface RegisterUserRequest {
  username: string;
  password: string;
}

export interface AuthResponse {
  token: string;
  user: User;
}

// Côté serveur uniquement
import type { SQLOutputValue } from "node:sqlite";

export type StoredUser = User & { passwordHash: string };

export interface UserRow {
  id: string;
  username: string;
  password_hash: string;
  is_admin: number;
  created_at: string;
  [key: string]: SQLOutputValue;
}

export interface AuthPayload {
  userId: string;
  username: string;
  isAdmin: boolean;
  exp: number;
}
```

### Côté serveur

Depuis la racine, installer `jose` avec `npm install -w backend jose`. Définir `JWT_SECRET` dans `backend/.env` avec une valeur aléatoire et exclure ce fichier de Git. Dans `backend/config.ts`, écrire `export const JWT_SECRET = process.env.JWT_SECRET;`.

Sous `backend/src/`, créer les fichiers suivants :

- `lib/jwt.ts` : création et vérification des jetons ;
- `lib/password.ts` : hachage et vérification des mots de passe ;
- `middleware/auth.ts` : ajouté à la chaîne de middlewares des routes à protéger, il vérifie la présence et la validité de l'en-tête `Authorization` des requêtes reçues. Si le jeton transmis par le client est valide, la requête est validée et son contexte est augmenté des informations de l'utilisateur ;
- `routes/users.ts` : inscription, connexion et consultation du profil. La déconnexion se fait côté client en supprimant le jeton.

1. Compléter la fonction `verifyJWT` du module `jwt.ts` donné ci-dessous :

    ```ts
    import { jwtVerify, SignJWT } from "jose";

    import { type AuthPayload, isAuthPayload } from "../model/interfaces.ts";

    import { JWT_SECRET } from "../../config.ts";

    if (!JWT_SECRET) throw new Error("JWT_SECRET is not set");
    const JWT_KEY = new TextEncoder().encode(JWT_SECRET);

    // Crée un jeton d'authentification
    // Signature HMAC-SHA-256 avec le secret partagé
    // Le jeton est valide pendant 24 heures et attribué à l'utilisateur contenu dans `payload`
    export async function createJWT(
      payload: Omit<AuthPayload, "exp">,
    ): Promise<string> {
      return await new SignJWT(payload)
        .setProtectedHeader({ alg: "HS256" })
        .setExpirationTime("24h")
        .sign(JWT_KEY);
    }

    // Passe le jeton à la fonction `jwtVerify` de la bibliothèque de JSON Web Tokens
    // Valide le type de l'objet retourné par `jwtVerify`, qui doit être conforme à `AuthPayload`
    // Retourne le payload s'il est valide, `null` sinon
    export async function verifyJWT(token: string): Promise<AuthPayload | null> {
      // À compléter...
    }
    ```

    Définir `isAuthPayload` dans `src/model/interfaces.ts`. Pour les mots de passe, placer les fonctions suivantes dans `lib/password.ts` :

    ```ts
    import { randomBytes, scrypt, timingSafeEqual } from "node:crypto";

    // Produit le hash d'un mot de passe donné en paramètre
    // Format : hash.salt
    export function hashPassword(password: string): Promise<string> {
      const salt = randomBytes(16).toString("hex");

      return new Promise((resolve, reject) => {
        scrypt(password, salt, 64, (err, derivedKey) => {
          if (err) reject(err);
          else resolve(`${derivedKey.toString("hex")}.${salt}`);
        });
      });
    }

    // Compare le mot de passe et le hash passés en paramètres, en ré-hashant le mot de passe
    export function verifyPassword(
      password: string,
      storedHash: string,
    ): Promise<boolean> {
      const [hash, salt] = storedHash.split(".");

      return new Promise((resolve, reject) => {
        scrypt(password, salt, 64, (err, derivedKey) => {
          if (err) return reject(err);
          const expected = Buffer.from(hash, "hex");
          // La comparaison à temps constant exige deux buffers de même longueur.
          resolve(expected.length === derivedKey.length &&
            timingSafeEqual(expected, derivedKey));
        });
      });
    }
    ```

2. Compléter le *middleware* `authMiddleware` qui sera utilisé pour protéger les routes nécessitant une authentification du client :

    ```ts
    import { createMiddleware } from "hono/factory";
    import { verifyJWT } from "../lib/jwt.ts";
    import { APIException, type AuthPayload } from "../model/interfaces.ts";

    export interface AuthEnv {
      Variables: { user: AuthPayload };
    }

    export const authMiddleware = createMiddleware<AuthEnv>(async (c, next) => {
      const authHeader = c.req.header("Authorization");

      // On vérifie s'il est bien formé
      if (!authHeader || !authHeader.startsWith("Bearer ")) {
        throw new APIException("UNAUTHORIZED", 401, "Missing or invalid token");
      }

      // On découpe l'en-tête pour récupérer le token, puis on le vérifie
      const token = authHeader.substring(7);
      const payload = await verifyJWT(token);

      // Erreur retournée en cas de token invalide
      if (!payload) {
        throw new APIException("UNAUTHORIZED", 401, "Invalid token");
      }

      // Mise à jour du contexte de la requête pour un utilisateur authentifié
      c.set("user", payload);

      // On passe au middleware suivant
      await next();
    });
    ```

3. Écrire les trois routes suivantes dans `src/routes/users.ts`. Dans `main.ts`, monter le routeur avec `app.route("/users", usersRouter)` pour obtenir le préfixe `/users` :

    ```ts
    import { Hono } from "hono";
    import { authMiddleware, type AuthEnv } from "../middleware/auth.ts";

    const router = new Hono<AuthEnv>();

    // Enregistrement d'un nouvel utilisateur (jamais administrateur)
    router.post("/register", async (c) => {
      // À compléter...
    });

    // Connexion utilisateur
    router.post("/login", async (c) => {
      // À compléter...
    });

    // Profil de l'utilisateur connecté
    router.get("/me", authMiddleware, (c) => {
      const user = c.get("user");
      // À compléter...
    });

    export default router;
    ```

    > De manière similaire à ce que l'on a fait pour les sondages et les votes, on peut créer un service (`services/user-service.ts`) qui centralise les fonctions en lien avec la gestion des utilisateurs. Cela permettra de garder le code des routes succinct.

    Retourner 400 pour une requête invalide, 409 pour un nom déjà pris et 401 (`UNAUTHORIZED`) pour un jeton absent ou invalide. À la connexion, retourner 401 avec le même message pour un nom inconnu et un mot de passe incorrect.

### Côté client

Pour bien comprendre la séparation des responsabilités, on crée plusieurs fichiers dans l'application React. Les trois premiers sont donnés ci-dessous :

- `contexts/AuthContext.ts` : "conteneur de l'état", fournit l'interface qui définit le contexte d'identification courant (c'est-à-dire l'utilisateur et le token retournés par le serveur après une connexion réussie). Permet d'accéder à l'état du contexte, et retourne une fonction qui permet de le modifier ;

    ```ts
    import { createContext } from "react";

    import { type AuthResponse } from "@polls/shared";

    export interface AuthContextValue {
      authResponse: AuthResponse | null;
      setAuthResponse: (authResponse: AuthResponse | null) => void;
    }

    export const AuthContext = createContext<AuthContextValue>({
      authResponse: null,
      setAuthResponse: () => {},
    });
    ```

- `contexts/AuthProvider.tsx` : composant *wrapper* qui englobe toute l'application et qui maintient effectivement l'état de ce contexte (en faisant appel à `useState`). Il est responsable de passer l'état de l'authentification à tous les composants enfants ;

    ```tsx
    import { type ReactNode, useState } from "react";

    import { AuthContext, type AuthContextValue } from "./AuthContext.ts";

    import { type AuthResponse } from "@polls/shared";

    export function AuthProvider({ children }: { children: ReactNode }) {
      const [authResponse, setAuthResponse] = useState<AuthResponse | null>(() => {
        const stored = localStorage.getItem("authResponse");

        return stored ? JSON.parse(stored) : null;
      });

      const value: AuthContextValue = { authResponse, setAuthResponse };

      return (
        <AuthContext.Provider value={value}>
          {children}
        </AuthContext.Provider>
      );
    }
    ```

    Compléter `AuthProvider` pour déconnecter l'utilisateur à l'expiration du jeton, ou immédiatement si le jeton a déjà expiré. Lire `exp` (en secondes depuis l'époque Unix) dans la deuxième partie du jeton, encodée en base64url.

- `hooks/useAuth.ts` : "accesseur / mutateur de l'état", lit le contexte d'authentification et fournit les méthodes pour agir dessus (`login`, `logout`). Fournit également une fonction *helper* `authFetch` qui ajoute l'en-tête `Authorization` aux requêtes HTTP `fetch` vers le serveur nécessitant d'être authentifié ;

```ts
import { useContext } from "react";

import { AuthContext } from "../contexts/AuthContext.ts";

import { type AuthResponse } from "@polls/shared";

export const useAuth = () => {
  const { authResponse, setAuthResponse } = useContext(AuthContext);

  const login = (response: AuthResponse) => {
    setAuthResponse(response);
    localStorage.setItem("authResponse", JSON.stringify(response));
  };

  const logout = () => {
    setAuthResponse(null);
    localStorage.removeItem("authResponse");
  };

  const authFetch = async (input: RequestInfo, init: RequestInit = {}) => {
    const token = authResponse?.token;

    const res = await fetch(input, {
      ...init,
      headers: {
        ...(init.headers ?? {}),
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
    });

    if (res.status === 401) {
      logout();
    }

    return res;
  };

  return {
    user: authResponse?.user ?? null,
    token: authResponse?.token ?? null,
    login,
    logout,
    authFetch,
  };
};
```

`authFetch` déconnecte l'utilisateur sur une réponse 401. Une réponse 403 (`FORBIDDEN`) indique un refus d'accès sans déconnexion. Dans les formulaires de connexion, d'inscription et de création de sondage, afficher `error.message` en cas de réponse `APIFailure`.

1. Il faut maintenant créer les composants nécessaires pour mettre en place l'authentification dans l'application client :

- `pages/Register.tsx` : formulaire de création d'un nouveau compte utilisateur ;
- `pages/Login.tsx` : point d'entrée pour la connexion d'un utilisateur, affiche un formulaire (nom d'utilisateur, mot de passe), envoie la requête de connexion au serveur, reçoit `AuthResponse` et appelle `login` pour mettre à jour le contexte d'authentification dans toute l'application ;
- `components/RestrictedGuest.tsx` : réserve les pages de connexion et d'inscription aux visiteurs non connectés ;
- `components/RestrictedLoggedIn.tsx` : réserve une page aux utilisateurs connectés.

    À titre d'exemple, ce dernier composant est donné ci-dessous. Il montre comment se servir de la fonction du hook `useAuth` :

    ```tsx
    import { Navigate } from "react-router";

    import { useAuth } from "../hooks/useAuth.ts";

    export function RestrictedLoggedIn({ children }: { children: React.ReactNode }) {
      // On récupère le token de l'utilisateur courant
      const { token } = useAuth();

      // S'il existe, c'est que l'utilisateur est authentifié : on affiche la page demandée
      // Sinon, on redirige l'utilisateur vers la page de connexion
      return token ? <>{children}</> : <Navigate to="/login" />;
    }
    ```

2. On crée aussi un composant `User` (`pages/User.tsx`) qui affiche une page qui comporte les informations sur l'utilisateur si ce dernier est connecté (nom, date d'inscription, statut d'administrateur). Ce composant doit être inaccessible si l'utilisateur n'est pas connecté (voir ci-dessous).

3. Mettre à jour le routeur de l'application dans `App.tsx`. On restreint l'accès au composant `User` en le déclarant sous un composant parent `RestrictedLoggedIn` :

```tsx
function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/" element={<Index />} />
          <Route path="/polls/:selectedPoll" element={<Poll />} />
          <Route path="/login" element={<RestrictedGuest><Login /></RestrictedGuest>} />
          <Route path="/register" element={<RestrictedGuest><Register /></RestrictedGuest>} />
          <Route
            path="/me"
            element={
              <RestrictedLoggedIn>
                <User />
              </RestrictedLoggedIn>
            }
          />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  );
}
```

### Nouvelles fonctionnalités

Grâce à l'ajout des utilisateurs et de l'authentification, on peut intégrer de nouvelles fonctionnalités à l'application :

1. Réserver la création de sondages et le vote aux utilisateurs connectés. Désactiver les boutons de vote pour les visiteurs et afficher « Log in to vote ».
2. Autoriser l'auteur à modifier et supprimer ses sondages. Un administrateur peut modifier ou supprimer tout sondage. Dans les autres cas, retourner 403 (`FORBIDDEN`).
3. Limiter le vote à un vote par utilisateur et par sondage (409 en cas de second vote). Vérifier que `polls.user_id` et `votes.user_id` référencent `users(id)` et que `votes` comporte la contrainte `UNIQUE (poll_id, user_id)`.

L'API WebSocket du navigateur ne permet pas de définir l'en-tête `Authorization`. Passer le jeton à `useVoteSocket` et l'inclure dans chaque vote :

```ts
export interface VoteCastMessage {
  type: "vote_cast";
  pollId: string;
  optionId: string;
  token: string;
}
```

Adapter `isVoteCastMessage`. Dans `handleVoteMessage`, vérifier le jeton avec `verifyJWT` et transmettre à `castVote` l'identifiant issu du jeton. Refuser le vote si le jeton manque ou est invalide.

___

## TP 6 : Déploiement

Dans ce TP, on va configurer les deux applications ainsi qu'un *reverse proxy* de manière à accéder au client à l'adresse suivante : `https://app.sor.localhost:4443`.

> Sous Linux, il n'est, par défaut, pas possible pour un processus utilisateur d'écouter sur un port privilégié ([inférieur à 1024](https://unix.stackexchange.com/a/16568)). Sur une machine personnelle, on peut [y remédier](https://superuser.com/a/892391) :
> - en donnant les privilèges `CAP_NET_BIND_SERVICE` à l'exécutable ;
> - en configuration le pare-feu pour rediriger un port privilégié vers un port plus haut ;
> - en désactivant complètement ce mécanisme de protection au niveau du noyau.
> Sur les machines du département, ces manipulations sont impossibles. On utilisera donc le port `4443` dans le cadre de ce TP.

### Création des certificats

1. Installation de `mkcert` :

```sh
# Ajouter un répertoire local au PATH
mkdir -p ~/.local/bin
echo 'export PATH="$PATH:$HOME/.local/bin"' >> ~/.bashrc
source ~/.bashrc

# Installer mkcert
curl -JLO "https://dl.filippo.io/mkcert/latest?for=linux/amd64"
chmod +x mkcert-v*-linux-amd64
mv mkcert-v*-linux-amd64 ~/.local/bin/mkcert
```

2. Génération des certificats :

```sh
# Générer un certificat pour :
# - le domaine sor.localhost
# - l'ensemble de ses sous-domaines (wildcard)
mkcert sor.localhost "*.sor.localhost"
```

3. Ajout de l'autorité de certification au navigateur :

    1. Dans Firefox : *Paramètres > Vie privée et sécurité > Afficher les certificats* ;
    2. Onglet *Autorité > Importer* ;
    3. Afficher le répertoire des certificats dans *Dossier personnel > Clic droit > Afficher les fichiers cachés* ;
    4. Se déplacer dans `~/.local/share/mkcert` ;
    5. Choisir le fichier `rootCA.pem` ;
    6. Cocher *"Confirmer cette AC pour identifier des sites web"* ;
    7. Valider avec *OK* ;
    8. Relancer Firefox ;
    9. Dans le répertoire des certificats, enregistrer le script suivant dans `https.ts` et exécuter `node https.ts` :

    ```ts
    import { readFileSync } from "node:fs";
    import { createServer } from "node:https";

    const server = createServer({
      cert: readFileSync("sor.localhost+1.pem"),
      key: readFileSync("sor.localhost+1-key.pem"),
    }, (_req, res) => res.end("Hello world"));

    server.listen(4443, "sor.localhost");
    ```

    10. Ouvrir la page [`https://sor.localhost:4443`](https://sor.localhost:4443) dans Firefox ;
    11. Constater qu'il n'y a pas d'avertissement de sécurité puis arrêter le serveur pour libérer le port 4443.

### Configuration du *reverse proxy*

1. Télécharger nginx et le déplacer dans un répertoire du `PATH` :

    ```sh
    curl -L https://github.com/jirutka/nginx-binaries/raw/refs/heads/binaries/nginx-1.28.2-x86_64-linux -o ~/.local/bin/nginx
    chmod +x ~/.local/bin/nginx
    ```

2. Écrire la configuration dans `nginx.conf` comme vu en cours.

3. Le serveur Node.js reste en HTTP derrière nginx. Lire `API_HOSTNAME` et `API_PORT` dans `process.env` (par défaut `localhost` et `8000`). Dans `frontend/.env`, définir `VITE_API_PROTOCOL=https`, `VITE_WS_PROTOCOL=wss`, `VITE_SERVER_HOST=api.sor.localhost` et `VITE_SERVER_PORT=4443`.

    > Note : côté client, il faut aussi préciser au serveur de développement Vite à quels noms d'hôte il est autorisé à répondre. On modifie le fichier `vite.config.ts` :

    ```ts
    import { defineConfig } from "vite";
    import react from "@vitejs/plugin-react";

    export default defineConfig({
      server: {
        port: 3000,
        // Ajouter le nom d'hôte du client ici
        allowedHosts: [
          "app.sor.localhost",
        ],
      },
      plugins: [react()],
    });
    ```

4. Depuis le répertoire contenant `nginx.conf`, lancer nginx puis recharger explicitement sa configuration après chaque modification :

    ```sh
    nginx -p "$PWD/" -c nginx.conf
    nginx -p "$PWD/" -c nginx.conf -s reload
    ```

<div class="hidden">
___

## TP 7 : Performances et fiabilité

### Jeux de tests

1. Côté serveur, utiliser `node:test` et `app.request()` sans lancer le serveur. Dans `backend/package.json`, définir le script `"test": "DB_PATH=:memory: node --env-file-if-exists=.env --test"`. Ouvrir la base avec `new DatabaseSync(process.env.DB_PATH || "polls.db")`. Dans `main_test.ts`, vérifier que `DB_PATH` vaut `:memory:` avant de créer les tables à partir de `sql/schema.sql`. Avec `npm test`, vérifier notamment qu'une modification refusée ne change ni le titre ni les options du sondage.

2. Côté client, installer `playwright-core` avec `npm install -D -w frontend playwright-core` depuis la racine. Écrire les tests *end-to-end* dans `frontend/e2e/polls.test.ts` avec `node:test`. Dans le conteneur, lancer Chromium avec `chromium.launch({ executablePath: "/usr/bin/chromium" })`. Démarrer les deux serveurs sur une base de test puis exécuter `npm run e2e` dans `frontend` (script `"e2e": "node --test e2e/*.test.ts"`).

### Profilage

1. Profiler le serveur depuis `backend` avec `node --env-file=.env --cpu-prof main.ts`.

2. Analysez le fichier résultat dans [cpupro](https://discoveryjs.github.io/cpupro/)

### Injection de trafic

1. Installer [JMeter](https://jmeter.apache.org/)

---

## TP 8 : Améliorations

> - Réutiliser les composants `Loading` et `ErrorMessage` du TP 3.
> - Contraintes :
>   - Limite sur la fréquence de vote

1. Ajouter un compteur du temps restant au sondage sur la page d'un sondage

- Présentation des résultats
- Interface de création d'un sondage
- Interface de gestion d'un sondage
- Accès aux sondages par lien public
- Génération d'un QR Code
- Accès protégé par mot de passe
- Type de sondage : dates
- Type de sondage : cagnotte
</div>
