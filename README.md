# web-apache-phpfpm

Stack minimale Apache (reverse proxy FastCGI) + PHP-FPM, avec deux modes de
déploiement : Docker Compose (dev local) et Kubernetes (voir `k8s/`).

## Architecture

- **apache/** : image `httpd:2.4-alpine`, sert de reverse proxy. `vhost.conf`
  route les requêtes `.php` vers `php-fpm:9000` en FastCGI
  (`SetHandler "proxy:fcgi://..."`) — Apache ne sait pas exécuter PHP
  lui-même. Modules `proxy`, `proxy_fcgi`, `rewrite` activés au build.
- **php-fpm/** : image `php:8.3-fpm-alpine`, exécute le PHP, n'expose rien en
  HTTP direct (port 9000 = protocole FastCGI, pas HTTP).
- **src/** : DocumentRoot commun (`index.php`).

## Utilisation en local (Docker Compose)

```bash
docker compose up --build     # build + démarre les deux services
docker compose up -d          # démarre en arrière-plan
docker compose down           # arrête et supprime les containers
docker compose logs -f apache
docker compose logs -f php-fpm
```

App accessible sur `http://localhost:8080`.

En local, `src/` est monté en bind-mount dans les deux containers
(`./src:/var/www/html`) : les modifications de code sont visibles
immédiatement, sans rebuild.

## Déploiement Kubernetes

Voir [`k8s/README.md`](k8s/README.md) pour le détail complet (build/publication
des images, manifestes, déploiement, scaling).

Résumé :

```bash
kubectl apply -k k8s/
kubectl get pods -n web
kubectl port-forward -n web svc/apache 8080:80
```

Les images utilisées en K8s (`ahceneaiti/web-apeche:1.0` et
`ahceneaiti/web-phpfpm:1.0`) embarquent le code de `src/` au build (`COPY`),
car Kubernetes n'a pas d'équivalent portable au bind-mount de dev local.

## Structure du dépôt

```
apache/           Dockerfile + vhost.conf (image Apache pour docker-compose)
php-fpm/          Dockerfile (image PHP-FPM pour docker-compose)
src/              Code PHP (DocumentRoot)
docker-compose.yml
k8s/              Manifestes Kubernetes + Dockerfiles dédiés + README
CLAUDE.md         Instructions pour Claude Code
```

Aucun build tool, linter ou test configuré dans ce repo.
