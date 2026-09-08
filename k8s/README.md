# Déploiement Kubernetes (apache + php-fpm)

Manifestes pour déployer sur un cluster Kubernetes (local minikube/kind ou
distant) la même stack que `docker-compose.yml` : Apache en reverse proxy
FastCGI devant PHP-FPM.

Les images sont publiées sur Docker Hub :
- `ahceneaiti/web-apache:1.2`
- `ahceneaiti/web-phpfpm:1.2`

Aucun build/chargement local n'est requis pour déployer : `kubectl apply -k
k8s/` suffit, le kubelet pull directement ces images depuis Docker Hub.

> **Note sur le tag 1.0** : la version `1.0` initialement publiée avait été
> buildée à partir des Dockerfiles `apache/Dockerfile` / `php-fpm/Dockerfile`
> (ceux de docker-compose), qui ne font **pas** de `COPY src/` — le code
> n'était présent que via le bind-mount local. Déployée telle quelle en K8s
> (sans bind-mount possible), `/var/www/html` était vide/inexistant, d'où
> l'erreur Apache `AH00112: Warning: DocumentRoot [/var/www/html] does not
> exist`. Le tag `1.1` a corrigé ce problème en étant buildé à partir de
> `k8s/apache.Dockerfile` / `k8s/php-fpm.Dockerfile` (avec `COPY src/`). Tag
> courant : `1.2` (même Dockerfiles, contenu `src/` à jour).
> **Ne pas redéployer les tags 1.0 / 1.1.**

## Différence importante avec docker-compose : le code PHP n'est plus bind-monté

En local, `docker-compose.yml` monte `./src:/var/www/html` dans les deux
containers (bind-mount), ce qui permet de modifier le code sans rebuild.

**Kubernetes n'a pas d'équivalent simple/portable à un bind-mount hôte.**
Les options existantes (PV `hostPath`, `initContainer` + volume partagé,
ConfigMap) sont soit non portables (hostPath dépend du nœud), soit limitées
en taille/nombre de fichiers (ConfigMap — ne conviendrait qu'à un
`index.php` isolé comme aujourd'hui, mais pas à une vraie appli PHP avec
plusieurs fichiers/dossiers).

**Choix retenu ici : builder les images avec le code PHP `COPY` dedans**,
approche idiomatique Kubernetes (image immuable, reproductible, déployable
sur n'importe quel nœud). Conséquence : **il faut rebuild + redeployer** à
chaque changement dans `src/` (pas de hot-reload comme en dev local).

Deux Dockerfiles dédiés ont été ajoutés dans `k8s/` (les Dockerfiles
`apache/Dockerfile` et `php-fpm/Dockerfile` utilisés par docker-compose ne
sont pas modifiés, pour ne pas casser le workflow de dev local) :

- `k8s/apache.Dockerfile`
- `k8s/php-fpm.Dockerfile`

Ils doivent être buildés avec le **contexte à la racine du repo** (et non
`./apache` ou `./php-fpm`) car ils ont besoin d'accéder à `src/` en plus des
fichiers de configuration Apache.

## Build et publication des images (Docker Hub)

Depuis la racine du repo, avec le namespace Docker Hub `ahceneaiti` :

```bash
docker build -f k8s/apache.Dockerfile   -t ahceneaiti/web-apache:1.2  .
docker build -f k8s/php-fpm.Dockerfile  -t ahceneaiti/web-phpfpm:1.2 .

docker login
docker push ahceneaiti/web-apache:1.2
docker push ahceneaiti/web-phpfpm:1.2
```

Après un build, vérifier que le code est bien présent avant de push (évite de
reproduire le bug du tag 1.0) :

```bash
docker run --rm ahceneaiti/web-apache:1.2  sh -c 'ls -la /var/www/html'
docker run --rm ahceneaiti/web-phpfpm:1.2  sh -c 'ls -la /var/www/html'
```

Les manifestes pointent sur ces images (`image: ahceneaiti/web-apache:1.2` et
`image: ahceneaiti/web-phpfpm:1.2`) avec `imagePullPolicy: IfNotPresent` (tag
versionné fixe, pas `latest`) : le kubelet les pull automatiquement depuis
Docker Hub, sans chargement manuel dans le cluster.

Pour une nouvelle version du code, incrémenter le tag (ex. `1.3`), rebuild,
push, puis mettre à jour le champ `image:` dans `apache-deployment.yaml` /
`php-fpm-deployment.yaml` avant de réappliquer (`kubectl apply -k k8s/`).
Ne jamais réutiliser un tag déjà publié : avec `imagePullPolicy:
IfNotPresent`, les nœuds ayant déjà mis l'ancienne image en cache ne
repulleraient pas la nouvelle version.

## Déploiement local sur kind

Prérequis : `kind` et `kubectl` installés, Docker qui tourne.

```bash
# 1. Créer le cluster avec le mapping de port 8080 -> nodePort 30080
kind create cluster --name web --config k8s/kind-config.yaml

# 2. Déployer la stack
kubectl apply -k k8s/

# 3. Attendre que les pods soient prêts
kubectl wait --for=condition=ready pod -l app.kubernetes.io/part-of=web -n web --timeout=120s

# 4. Ouvrir http://localhost:8080
```

Le mapping vient de `k8s/kind-config.yaml` (`extraPortMappings`
`containerPort: 30080` -> `hostPort: 8080`), qui doit rester aligné avec
`nodePort: 30080` dans `apache-service.yaml`.

Suppression du cluster :

```bash
kind delete cluster --name web
```

### Images locales (sans passer par Docker Hub)

Par défaut les manifestes pullent `ahceneaiti/web-apache:1.2` et
`ahceneaiti/web-phpfpm:1.2` depuis Docker Hub. Pour itérer en local sur une
image non publiée, la builder puis l'injecter dans le cluster kind :

```bash
docker build -f k8s/apache.Dockerfile  -t web-apache:dev  .
docker build -f k8s/php-fpm.Dockerfile -t web-phpfpm:dev  .

kind load docker-image web-apache:dev web-phpfpm:dev --name web
```

Puis pointer les champs `image:` des deux Deployments sur `web-apache:dev` /
`web-phpfpm:dev` (garder `imagePullPolicy: IfNotPresent` : l'image est déjà
dans le nœud, aucun pull nécessaire). Relancer `kind load` + `kubectl rollout
restart deployment -n web` à chaque rebuild.

## Déploiement (cluster générique)

```bash
kubectl apply -k k8s/
```

Cela crée le namespace `web` et les Deployments/Services `apache` et
`php-fpm` dedans.

## Déploiement via Argo CD

Manifeste `Application` fourni dans `argocd/application.yaml` (hors de `k8s/`
pour ne pas être ramassé par le kustomize applicatif).

```bash
# Sur le cluster où tourne Argo CD
kubectl apply -f argocd/application.yaml
```

Il pointe sur `https://github.com/ahceneaiti-svg/web-apache-phpfpm.git`,
révision `main`, path `k8s` (kustomize auto-détecté). `syncPolicy.automated`
(prune + selfHeal) : tout changement mergé sur `main` est appliqué au
cluster, toute dérive manuelle est corrigée.

```bash
argocd app get web
argocd app sync web    # sync manuel ponctuel si besoin
```

## Vérification

```bash
kubectl get pods -n web
kubectl get svc -n web
kubectl logs -n web -l app.kubernetes.io/name=apache -f
kubectl logs -n web -l app.kubernetes.io/name=php-fpm -f
```

## Accès à l'application

Le service `apache` est exposé en `NodePort` (port 30080) pour rester simple
(pas d'Ingress Controller dans ce projet) :

```bash
# minikube
minikube service apache -n web --url

# kind : cluster créé avec k8s/kind-config.yaml -> http://localhost:8080
# (voir section "Déploiement local sur kind" ci-dessus)
```

Alternative universelle, sans dépendre du type de cluster :

```bash
kubectl port-forward -n web svc/apache 8080:80
# puis http://localhost:8080
```

Le service `php-fpm` reste en `ClusterIP` (port 9000, protocole FastCGI, pas
HTTP) et n'est joignable que depuis l'intérieur du cluster — exactement
comme en docker-compose où seul `apache` publie un port hôte.

## Scaling

```bash
kubectl scale deployment apache  -n web --replicas=4
kubectl scale deployment php-fpm -n web --replicas=4
```

Un `HorizontalPodAutoscaler` n'a pas été ajouté par défaut car il nécessite
le `metrics-server` installé sur le cluster ; à ajouter si besoin
(`kubectl autoscale deployment apache -n web --cpu-percent=70 --min=2 --max=10`).

## Fichiers

| Fichier | Rôle |
|---|---|
| `namespace.yaml` | Namespace dédié `web` |
| `kind-config.yaml` | Config cluster kind : mappe `localhost:8080` -> nodePort 30080 |
| `apache.Dockerfile` | Image Apache pour K8s (code PHP `COPY` dedans) |
| `php-fpm.Dockerfile` | Image PHP-FPM pour K8s (code PHP `COPY` dedans) |
| `apache-deployment.yaml` | Deployment Apache (2 replicas, probes HTTP) |
| `apache-service.yaml` | Service `apache`, type `NodePort` (30080) |
| `php-fpm-deployment.yaml` | Deployment PHP-FPM (2 replicas, probes TCP) |
| `php-fpm-service.yaml` | Service `php-fpm`, type `ClusterIP` (9000), nom en dur requis par `vhost.conf` |
| `kustomization.yaml` | Permet `kubectl apply -k k8s/` |
| `../argocd/application.yaml` | `Application` Argo CD (source = ce repo, path `k8s`) |
