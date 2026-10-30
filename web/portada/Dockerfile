# Portada web del juego: MyAAC 1.9.5 (rama 1.x estable, publicada el 23-sep-2026) + tema y plugin propios.
#
# PHP fijado a 8.4.27 (imagen oficial, por digest): es la primera 8.4 con el arreglo de PHP2Shell
# (CVE-2026-109618 / CVE-2026-109619, aviso del 21-oct-2026; afecta a todo PHP 5.4–8.5.11). Nunca un tag flotante:
# para subir de versión, cambiar tag Y digest juntos y comprobar `php -v` en la imagen nueva.
FROM php:8.4.27-apache@sha256:a0b75cee7023ba2c127138dcad2ecc6ec7e09435534645e70450f29f24ea2a5a

ARG MYAAC_VERSION=1.9.5
ARG MYAAC_SHA256=30c8bad37c6b3ec10b227a0bd81660fdb932742ab10fcc2d6f1271aa8c4bb29d

RUN docker-php-ext-install pdo_mysql \
 && a2enmod rewrite headers \
 && mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

# El código de MyAAC viene del tarball oficial de la versión fijada (con vendor/), verificado por sha256.
# El instalador web (install/) se saca de la raíz pública: nunca es alcanzable por HTTP. Lo que hace falta de él
# (schema.sql) lo usa /opt/portada/instalar.php desde la línea de comandos.
RUN set -eux; \
    curl -fsSL -o /tmp/myaac.tgz "https://github.com/slawkens/myaac/releases/download/v${MYAAC_VERSION}/myaac-${MYAAC_VERSION}.tar.gz"; \
    echo "${MYAAC_SHA256}  /tmp/myaac.tgz" | sha256sum -c -; \
    tar xzf /tmp/myaac.tgz -C /tmp; \
    rm -rf /var/www/html; \
    mv "/tmp/myaac-${MYAAC_VERSION}" /var/www/html; \
    rm /tmp/myaac.tgz; \
    cd /var/www/html; \
    mkdir -p /opt/myaac-install; \
    mv install /opt/myaac-install/install; \
    mv .htaccess.dist .htaccess; \
    rm -f plugins/example.json; \
    rm -rf plugins/account-create-hint* plugins/email-confirmed-reward* templates/tibiacom

# zz-: se carga DESPUÉS de security.conf de Debian, que si no deja «ServerTokens OS» (Server: Apache/2.4.x (Debian)).
COPY apache-portada.conf /etc/apache2/conf-enabled/zz-portada.conf
COPY php-portada.ini "$PHP_INI_DIR/conf.d/portada.ini"
COPY config.portada.php instalar.php /opt/portada/
COPY --chmod=755 entrypoint.sh /usr/local/bin/portada-entrypoint
COPY plugin/otmmo.json /var/www/html/plugins/otmmo.json
COPY plugin/otmmo /var/www/html/plugins/otmmo
COPY tema/otmmo /var/www/html/templates/otmmo
# Los navegadores piden /favicon.ico aunque la página enlace otro: el faro también en la raíz.
COPY tema/otmmo/icono/favicon.ico /var/www/html/favicon.ico

# config.local.php solo apunta a la config versionada (que lee las credenciales con getenv). Es de root y de solo
# lectura: si alguien guarda ajustes «de config» desde el panel de MyAAC, falla en vez de escribir la contraseña en disco.
RUN set -eux; \
    printf '<?php\nrequire "/opt/portada/config.portada.php";\n' > /var/www/html/config.local.php; \
    chown -R root:root /var/www/html; \
    # El tarball de MyAAC trae todo en 777: sin esto www-data podría reescribir el código PHP. Solo escribe donde se le da.
    chmod -R go-w /var/www/html; \
    chmod 444 /var/www/html/config.local.php; \
    chown -R www-data:www-data /var/www/html/system/cache /var/www/html/system/logs \
        /var/www/html/system/php_sessions /var/www/html/images/guilds /var/www/html/images/gallery \
        /var/www/html/images/editor; \
    mkdir -p /srv/servidor

ENTRYPOINT ["portada-entrypoint"]
CMD ["apache2-foreground"]
