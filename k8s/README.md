# Déploiement Kubernetes (apache + php-fpm)

Manifestes pour déployer sur un cluster Kubernetes (local minikube/kind ou
distant) la même stack que `docker-compose.yml` : Apache en reverse proxy
FastCGI devant PHP-FPM.

Les images sont publiées sur Docker Hub :
- `ahceneaiti/web-apeche:1.0`
- `ahceneaiti/web-phpfpm:1.0`

Aucun build/chargement local n'est requis pour déployer : `kubectl apply -k
k8s/` suffit, le kubelet pull directement ces images depuis Docker Hub.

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
docker build -f k8s/apache.Dockerfile   -t ahceneaiti/web-apeche:1.0  .
docker build -f k8s/php-fpm.Dockerfile  -t ahceneaiti/web-phpfpm:1.0 .

docker login
docker push ahceneaiti/web-apeche:1.0
docker push ahceneaiti/web-phpfpm:1.0
```

Les manifestes pointent sur ces images (`image: ahceneaiti/web-apeche:1.0` et
`image: ahceneaiti/web-phpfpm:1.0`) avec `imagePullPolicy: IfNotPresent` (tag
versionné fixe, pas `latest`) : le kubelet les pull automatiquement depuis
Docker Hub, sans chargement manuel dans le cluster.

Pour une nouvelle version du code, incrémenter le tag (ex. `1.1`), rebuild,
push, puis mettre à jour le champ `image:` dans `apache-deployment.yaml` /
`php-fpm-deployment.yaml` avant de réappliquer (`kubectl apply -k k8s/`).

## Déploiement

```bash
kubectl apply -k k8s/
```

Cela crée le namespace `web` et les Deployments/Services `apache` et
`php-fpm` dedans.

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

# kind (nécessite un mapping de port au moment de la création du cluster,
# sinon utiliser le port-forward ci-dessous)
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
| `apache.Dockerfile` | Image Apache pour K8s (code PHP `COPY` dedans) |
| `php-fpm.Dockerfile` | Image PHP-FPM pour K8s (code PHP `COPY` dedans) |
| `apache-deployment.yaml` | Deployment Apache (2 replicas, probes HTTP) |
| `apache-service.yaml` | Service `apache`, type `NodePort` (30080) |
| `php-fpm-deployment.yaml` | Deployment PHP-FPM (2 replicas, probes TCP) |
| `php-fpm-service.yaml` | Service `php-fpm`, type `ClusterIP` (9000), nom en dur requis par `vhost.conf` |
| `kustomization.yaml` | Permet `kubectl apply -k k8s/` |
