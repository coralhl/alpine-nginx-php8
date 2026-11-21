
# Docker PHP-FPM 8 & Nginx on 🏔️ Alpine Linux

![size](https://img.shields.io/docker/image-size/coralhl/alpine-nginx-php8/latest?color=0eb305) ![version](https://img.shields.io/docker/v/coralhl/alpine-nginx-php8/latest?color=eb7a09) ![pulls](https://img.shields.io/docker/pulls/coralhl/alpine-nginx-php8?color=2b75d6) ![stars](https://img.shields.io/docker/stars/coralhl/alpine-nginx-php8?color=e6a50e) [<img src="https://img.shields.io/badge/github-coralhl-blue?logo=github">](https://github.com/coralhl)

* Built on the lightweight and secure Alpine Linux distribution
* Small Docker image size (+/-60MB)
* Uses PHP 8 for better performance, lower CPU usage & memory footprint
* Optimized for ~20 concurrent users
* Optimized to use low amount of resources when there's no traffic (by using PHP-FPM's dynamic PM)
* Nginx workers and PHP-FPM run under a non-privileged user (`abc`) for better security. Supervisord, the nginx master process and cron run as root
* Follows the KISS principle (Keep It Simple, Stupid) to make it easy to understand and adjust the image to your needs

![nginx 1.30.6](https://img.shields.io/badge/nginx-1.30-brightgreen.svg)
![php 8](https://img.shields.io/badge/php-8.5-brightgreen.svg)
![php 8](https://img.shields.io/badge/php-8.4-brightgreen.svg)
![php 8](https://img.shields.io/badge/php-8.3-brightgreen.svg)
![php 8](https://img.shields.io/badge/php-8.2-brightgreen.svg)
![License MIT](https://img.shields.io/badge/license-MIT-blue.svg)

**Tags:** alpine-nginx-php8: latest, 8.5, 8.4, 8.3, 8.2

**NOTE** If you are upgrading from PHP **8.1 to 8.2** or from **8.2 to 8.3** or from **8.3 to 8.4** or from **8.4 to 8.5**, you may need to run `composer update` to upgrade php packages, because some packages under 8.1/8.2 are not supported in 8.2/8.3 or 8.3/8.4 or 8.4/8.4

## Includes

* bash
* dcron
* Composer
* GD2
* Various other extensions (like SimpleXML, see below)
* MySQL CLI
* PostgreSQL CLI

This image is built on GitHub actions and available on [Docker Hub](https://hub.docker.com/r/coralhl/alpine-nginx-php8).

## Usage

```
docker pull coralhl/alpine-nginx-php8:latest
```
or
```
docker pull coralhl/alpine-nginx-php8:8.3
```

### COMPOSE
```yaml
services:
  php82:
    image: coralhl/alpine-nginx-php8:8.2
    container_name: php82
    environment:
      TZ: Europe/Moscow
    restart: always
```

### DEFAULT SETTINGS
| Parameter | Value | Description |
| --- | --- | --- |
| `user` | abc | user inside docker |
| `user's home` | /home/user | home directory of user abc |
| `www` | /var/www/html | webroot content directory (see `WEBROOT`) |
| `conf` | /var/www/html/conf | you can put your files `nginx.conf` and `nginx-site.conf` in this directory or your own config file |
| `scripts` | /var/www/html/scripts | this directory can contain your scripts that will be run when the container starts up |
| `supervisor logs` | /var/log/supervisor | supervisor logs is saved here by default |
| `nginx logs` | /var/log/nginx | nginx logs is saved here by default |
| `php logs` | /var/log/php | php logs is saved here by default |

### ENVIRONMENT
| Parameter | Description | Default |
| --- | --- | --- |
| `TZ` | [Time Zone](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones) | `Europe/Moscow` |
| `PUID` | UID of the non-privileged user `abc` | `1000` |
| `PGID` | GID of the non-privileged user `abc` | `1000` |
| `WEBROOT` | Site files path, e.g. `/home/user/www` | `/var/www/html` |
| `CHOWN_WEBROOT` | `1` — chown `WEBROOT` to `abc` on startup | `0` (no chown) |
| `ERRORS` | `1` — enable `display_errors` | `0` (`display_errors = off`) |
| `PHP_ERRORS_STDERR` | `1` — write PHP errors to stderr | `0` (`/var/log/php/error.log`) |
| `PHP_MEM_LIMIT` | `memory_limit`, e.g. `1024M` | `128M` |
| `PHP_POST_MAX_SIZE` | `post_max_size`, e.g. `2048M` | `100M` |
| `PHP_UPLOAD_MAX_FILESIZE` | `upload_max_filesize`, e.g. `3072M` | `100M` |
| `PHP_REDIS_SESSION_HOST` | Redis host for sessions, e.g. `192.168.1.10` | unset (`session.save_handler = files`) |
| `REAL_IP_HEADER` | `1` — trust `X-Forwarded-For` from `REAL_IP_FROM` | `0` (disabled) |
| `REAL_IP_FROM` | Trusted CIDR used when `REAL_IP_HEADER=1` | `172.16.0.0/12` |
| `RUN_SCRIPTS` | `1` — run files from `/var/www/html/scripts/*` on startup | `0` (no scripts) |

## Configuration
In [config/](config/) you'll find the default configuration files for Nginx, PHP and PHP-FPM.
If you want to extend or customize that you can do so by mounting a configuration file in the correct folder.

You may check [start.sh](https://github.com/coralhl/alpine-nginx-php8/blob/master/start.sh) for more information about what it can do.

## PHP Modules

In this image it contains following PHP modules:

```
# php -m
[PHP Modules]
bcmath
Core
ctype
curl
date
dom
exif
fileinfo
filter
ftp
gd
hash
iconv
igbinary
imagick
imap
intl
json
libxml
mbstring
memcache
memcached
msgpack
mysqli
mysqlnd
openssl
pcntl
pcre
PDO
pdo_mysql
pdo_pgsql
pdo_sqlite
pgsql
Phar
posix
random
readline
redis
Reflection
session
SimpleXML
soap
sockets
sodium
SPL
sqlite3
standard
tokenizer
xml
xmlreader
xmlwriter
Zend OPcache
zip
zlib

[Zend Modules]
Zend OPcache
```

> For PHP 8.5, OPcache is compiled into the binary in Alpine 3.24 — there is no separate `php85-opcache` package to install.

## BUILT WITH
* [mimalloc](https://github.com/coralhl/alpine-base-docker)
