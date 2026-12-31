# syntax=docker/dockerfile:1.29.0@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
FROM php:8.5-fpm@sha256:d553ecd923f2c205b416b0823015d9dc1553ac6f45cc9eda534eccb5fa7fd1d9 AS app
LABEL org.opencontainers.image.source="https://github.com/nmartinezc4-glitch/academic-system-aws-infra"

# Actualizar paquetes base y purgar cabeceras de kernel tras compilar extensiones
RUN apt-get update \
 && apt-get upgrade -y --no-install-recommends \
 && apt-get install -y --no-install-recommends \
    libfreetype6-dev \
    libicu-dev \
    libjpeg62-turbo-dev \
    libpng-dev \
    libpq-dev \
    libzip-dev \
    unzip \
 && docker-php-ext-configure gd --with-freetype --with-jpeg \
 && docker-php-ext-install -j"$(nproc)" gd intl pdo_pgsql zip \
 && apt-mark manual libfreetype6 libicu76 libjpeg62-turbo libpng16-16t64 libpq5 libzip5 \
 && apt-get purge -y --auto-remove \
    libfreetype6-dev libicu-dev libjpeg62-turbo-dev libpng-dev libpq-dev libzip-dev \
    libc6-dev linux-libc-dev \
 && rm -rf /var/lib/apt/lists/*

RUN mv "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini"

COPY --from=composer:2.11.4@sha256:e9b7acaf51666397cca0df2e570b7e1bf01a3bb8154737244025b6e215baaa0e /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/app
ENV APP_ENV=prod

COPY composer.json composer.lock symfony.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --prefer-dist --no-interaction

COPY . .
RUN composer dump-autoload --classmap-authoritative --no-dev --no-scripts \
 && php bin/console importmap:install \
 && php bin/console asset-map:compile \
 && mkdir -p var public/uploads \
 && chown -R www-data:www-data var public/uploads

HEALTHCHECK --interval=15s --timeout=3s --start-period=10s --retries=3 \
  CMD bash -c ': < /dev/tcp/127.0.0.1/9000' || exit 1

USER www-data
EXPOSE 9000

FROM nginx:stable-alpine@sha256:8eb04fe3b385090e9aa02961f77398ad09b6bf33ab07f6669a5bb7acce22c0d3 AS web
LABEL org.opencontainers.image.source="https://github.com/nmartinezc4-glitch/academic-system-aws-infra"
# Parche temporal de paquetes Alpine (libxml2, openssl/libcrypto3/libssl3, busybox): quitar cuando nginx:stable-alpine los incluya
RUN apk upgrade --no-cache libxml2 libcrypto3 libssl3 busybox busybox-binsh ssl_client
COPY docker/nginx/default.conf /etc/nginx/conf.d/default.conf
COPY --from=app /var/www/app/public /var/www/app/public

HEALTHCHECK --interval=15s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q --spider http://127.0.0.1/login || exit 1
