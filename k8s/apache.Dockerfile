# Dockerfile Apache dédié à Kubernetes.
#
# Contrairement à docker-compose.yml (bind-mount ./src:/var/www/html), Kubernetes
# n'a pas d'équivalent simple/portable au bind-mount de dev. Le code PHP est donc
# COPY dans l'image au build (approche idiomatique K8s : image immuable).
# Un rebuild + redeploy est nécessaire à chaque changement de code (cf. k8s/README.md).
#
# IMPORTANT : ce Dockerfile doit être buildé avec le contexte à la racine du repo
# (pas ./apache), car il a besoin à la fois de apache/vhost.conf et de src/ :
#   docker build -f k8s/apache.Dockerfile -t ahceneaiti/web-apache:1.1 .
#   docker push ahceneaiti/web-apache:1.1

FROM httpd:2.4-alpine

# Active les modules nécessaires pour le proxy FastCGI vers php-fpm
RUN sed -i \
    -e 's/^#\(LoadModule proxy_module .*\)/\1/' \
    -e 's/^#\(LoadModule proxy_fcgi_module .*\)/\1/' \
    -e 's/^#\(LoadModule rewrite_module .*\)/\1/' \
    /usr/local/apache2/conf/httpd.conf

COPY apache/vhost.conf /usr/local/apache2/conf/extra/vhost.conf

RUN echo "Include conf/extra/vhost.conf" >> /usr/local/apache2/conf/httpd.conf

# Code applicatif embarqué dans l'image (pas de volume partagé en K8s)
COPY src/ /var/www/html/

EXPOSE 80
