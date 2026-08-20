# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Vue d'ensemble

Stack Docker Compose minimale : Apache (reverse proxy FastCGI) + PHP-FPM. Deux services séparés, code PHP monté en volume partagé.

## Commandes

```bash
docker compose up --build     # build + démarre les deux services
docker compose up -d          # démarre en arrière-plan
docker compose down           # arrête et supprime les containers
docker compose logs -f apache # logs Apache (stdout/stderr mappés en clair)
docker compose logs -f php-fpm
```

App accessible sur `http://localhost:8080`.

Aucun build tool, linter ou test configuré dans ce repo.

## Architecture

- **apache/** : image `httpd:2.4-alpine`, sert de reverse proxy. `vhost.conf` route les requêtes `.php` vers `php-fpm:9000` en FastCGI (`SetHandler "proxy:fcgi://..."`) — Apache ne sait pas exécuter PHP lui-même. Modules `proxy`, `proxy_fcgi`, `rewrite` activés au build via sed sur `httpd.conf`.
- **php-fpm/** : image `php:8.3-fpm-alpine`, exécute le PHP, n'expose rien en HTTP direct (port 9000 = protocole FastCGI, pas HTTP).
- **src/** : DocumentRoot commun, monté en volume dans les deux containers (`./src:/var/www/html`) — modifs sur l'hôte visibles immédiatement, pas de rebuild nécessaire pour du code PHP.
- Les deux services communiquent via le réseau Docker `webnet`; le nom de service `php-fpm` fait office de hostname DNS interne (utilisé dans `vhost.conf`).
- Seul `apache` expose un port hôte (`8080:80`); `php-fpm` n'est joignable que depuis le réseau interne.

Pour ajouter des modules Apache, des extensions PHP ou des dépendances (Composer), modifier le Dockerfile correspondant et rebuild (`docker compose up --build`).
