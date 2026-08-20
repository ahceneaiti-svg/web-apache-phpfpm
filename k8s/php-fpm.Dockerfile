# Dockerfile PHP-FPM dédié à Kubernetes.
#
# Même logique que k8s/apache.Dockerfile : le code src/ est COPY dans l'image
# au lieu d'être bind-mounté (voir k8s/README.md pour le détail du choix).
#
# À builder avec le contexte à la racine du repo :
#   docker build -f k8s/php-fpm.Dockerfile -t ahceneaiti/web-phpfpm:1.0 .
#   docker push ahceneaiti/web-phpfpm:1.0

FROM php:8.3-fpm-alpine

WORKDIR /var/www/html

# Code applicatif embarqué dans l'image (pas de volume partagé en K8s)
COPY src/ /var/www/html/

EXPOSE 9000
