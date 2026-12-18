ARG BASE_IMAGE=coralhl/alpine-base:3.25.1
ARG PHP_MIN_VER=8.4.29
ARG NGINX_MIN_VER=1.30.9
ARG FLAVOR=nginx
FROM ${BASE_IMAGE}
ARG PHP_MIN_VER
ARG NGINX_MIN_VER
ARG FLAVOR

LABEL Maintainer="coral xciii <coralhl@gmail.com>" \
      Description="Lightweight container with Nginx & PHP-FPM 8 based on Alpine Linux."

ARG PHP_VER_NUM="84"
ARG PHP_VER="php"$PHP_VER_NUM

ENV PHP_VER=$PHP_VER
ENV PHP_VER_NUM=$PHP_VER_NUM
ENV TZ=Europe/Moscow

USER root

# Install packages. PHP_MIN_VER / NGINX_MIN_VER are floor constraints:
# security updates within the same upstream branch are still applied.
RUN apk --no-cache add ${PHP_VER}~${PHP_MIN_VER} \
    ${PHP_VER}-bcmath \
    ${PHP_VER}-ctype \
    ${PHP_VER}-curl \
    ${PHP_VER}-dom \
    ${PHP_VER}-exif \
    ${PHP_VER}-fileinfo \
    ${PHP_VER}-fpm~${PHP_MIN_VER} \
    ${PHP_VER}-ftp \
    ${PHP_VER}-gd \
    ${PHP_VER}-iconv \
    ${PHP_VER}-intl \
    ${PHP_VER}-mbstring \
    ${PHP_VER}-mysqli \
    ${PHP_VER}-opcache \
    ${PHP_VER}-openssl \
    ${PHP_VER}-pcntl \
    ${PHP_VER}-pdo \
    ${PHP_VER}-pdo_mysql \
    ${PHP_VER}-pdo_pgsql \
    ${PHP_VER}-pdo_sqlite \
    ${PHP_VER}-pgsql \
    ${PHP_VER}-pecl-apcu \
    ${PHP_VER}-pecl-igbinary \
    ${PHP_VER}-pecl-imagick \
    ${PHP_VER}-pecl-memcache \
    ${PHP_VER}-pecl-memcached \
    ${PHP_VER}-pecl-msgpack \
    ${PHP_VER}-pecl-redis \
    ${PHP_VER}-phar \
    ${PHP_VER}-posix \
    ${PHP_VER}-session \
    ${PHP_VER}-simplexml \
    ${PHP_VER}-soap \
    ${PHP_VER}-sodium \
    ${PHP_VER}-sqlite3 \
    ${PHP_VER}-tokenizer \
    ${PHP_VER}-xml \
    ${PHP_VER}-xmlreader \
    ${PHP_VER}-xmlwriter \
    ${PHP_VER}-zip \
    bash dcron libcap c-client $( [ "$FLAVOR" = "nginx" ] && echo "nginx~${NGINX_MIN_VER}" ) mysql-client postgresql-client supervisor \
    # bitrix utils
    gifsicle jpegoptim libwebp-tools msmtp optipng \
  && ${PHP_VER} -r "copy('https://getcomposer.org/installer', 'composer-setup.php');" \
  && ${PHP_VER} composer-setup.php --install-dir=/usr/local/bin --filename=composer \
  && ln -snf /usr/bin/${PHP_VER} /usr/bin/php \
  && ln -snf /usr/sbin/php-fpm${PHP_VER_NUM} /usr/bin/php-fpm

# PHP 8.4 no longer ships imap as an Alpine package (upstream moved it to PECL).
RUN apk add --no-cache --virtual .build-imap \
      ${PHP_VER}-dev imap-dev build-base autoconf openssl-dev \
  && curl -fsSL https://pecl.php.net/get/imap-1.0.3.tgz -o /tmp/imap.tgz \
  && tar -xzf /tmp/imap.tgz -C /tmp \
  && cd /tmp/imap-1.0.3 \
  && phpize${PHP_VER_NUM} \
  && ./configure --with-php-config=/usr/bin/php-config${PHP_VER_NUM} --with-imap=/usr --with-imap-ssl \
  && make -j"$(nproc)" \
  && make install \
  && printf 'extension=imap.so\n' > /etc/${PHP_VER}/conf.d/zz-imap.ini \
  && cd / \
  && rm -rf /tmp/imap.tgz /tmp/imap-1.0.3 \
  && apk del .build-imap

# Assert the resolved versions match versions.json. CI publishes the PHP patch as a full tag
# (e.g. 8.4.29), so the image must be exactly this version. A "-rN" security bump still passes,
# because it does not change the reported version; a new upstream patch must be recorded in
# versions.json first, which also moves the published full tag.
RUN php -v | head -1 | grep -q "PHP ${PHP_MIN_VER}" \
 && if [ "$FLAVOR" = "nginx" ]; then nginx -v 2>&1 | grep -q "nginx/${NGINX_MIN_VER}"; fi \
 && php -m | grep -qi '^imap$'

# Install configs conditionally by flavor
COPY config/ /tmp/config/
COPY start.sh /start.sh
RUN mkdir -p /etc/supervisor/conf.d \
 && cp /tmp/config/supervisord.conf /etc/supervisord.conf \
 && cp /tmp/config/sv-php-fpm.conf /etc/supervisor/conf.d/php-fpm.conf \
 && cp /tmp/config/sv-dcron.conf /etc/supervisor/conf.d/dcron.conf \
 && cp /tmp/config/php.ini /etc/${PHP_VER}/conf.d/custom.ini \
 && if [ "$FLAVOR" = "nginx" ]; then \
      cp /tmp/config/nginx.conf /etc/nginx/nginx.conf; \
      cp /tmp/config/nginx-default.conf /etc/nginx/conf.d/default.conf; \
      cp /tmp/config/sv-nginx.conf /etc/supervisor/conf.d/nginx.conf; \
      cp /tmp/config/fpm-pool.conf /etc/${PHP_VER}/php-fpm.d/www.conf; \
    else \
      cp /tmp/config/fpm-pool-tcp.conf /etc/${PHP_VER}/php-fpm.d/www.conf; \
    fi \
 && rm -rf /tmp/config

# Setup dirs
RUN  mkdir -p /var/log/supervisor \
  && mkdir -p /var/www/html \
  && mkdir -p /var/log/php \
# Make sure files/folders needed by the processes are accessable when they run under the abc user (uid 1000)
  && chown -R abc:abc /var/www/html \
  && if [ -d /var/log/nginx ]; then chown -R abc:abc /var/log/nginx; fi \
  && chown -R abc:abc /var/log/php \
  # Set permissions for dcron
  && addgroup abc cron \
  && chgrp cron /usr/bin/crontab \
  && chmod 4750 /usr/bin/crontab \
# Set default timezone  
  && ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone \
# Set path in php-fpm.conf
  && sed -i 's|/etc/php/|/etc/'"$PHP_VER"'/|' /etc/supervisor/conf.d/php-fpm.conf \
# Allow to start service as non-root and bind to "privileged" ports (ports less than 1024)
  #&& setcap 'cap_net_bind_service=+ep' /usr/bin/php83 \
  && chmod +x /start.sh

# Add application
WORKDIR /var/www/html
COPY --chown=abc web/ /var/www/html/

# Expose the port nginx is reachable on
EXPOSE 80 9000

# Let supervisord start nginx & php-fpm
CMD ["/start.sh"]
