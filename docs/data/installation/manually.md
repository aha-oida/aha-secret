---
title: Manually
parent: Installation
nav_order: 1
layout: default
---

## Manual Installation

This guide describes how to install [aha-secret] manually.
You will need a server and a dns entry for the server.

For manual installation we will install the following dependencies:

## Ruby

Install ruby e.g. with a version manager (asdf, chruby, rvm, rbenv)

See [.ruby-version](https://github.com/aha-oida/aha-secret/blob/main/.ruby-version) for the ruby version used in this project.

Ruby from the distribution package manager is not recommended, because it is often outdated.

## Reverse proxy software

E.g. nginx, apache, caddy

See [Configuration]({{ '/configuration' | relative_url }}) for an example nginx configuration.

## Aha-secret code

You don't need all the files in this repository for a deployment.
You could clone the repository in your home directory and then copy the files you need to your project directory.
Or let git do the work for you:

```bash
# in your home directory
git clone https://github.com/aha-oida/aha-secret.git

cd aha-secret

# let's assume you want to copy the files to /var/www/aha-secret/current
mkdir -p /var/www/aha-secret/current
git archive | /usr/bin/env tar -xf - -C  /var/www/aha-secret/current
```

## systemd service

Create a systemd service file for the aha-secret application.

```bash
# /etc/systemd/system/aha-secret.service
[Unit]
Description=Aha-secret service
Wants=nginx.service
# After=network.target nginx.service

[Service]
Type=simple
User=[your-username]
Group=[your-group]
WorkingDirectory=/var/www/aha-secret/current
# Optional: pass environment variables directly (Environment=...) or via a file (plain KEY=value, no `export`)
# EnvironmentFile=/var/www/aha-secret/current/.env
ExecStart=/your/path/to/bundle exec puma -e production -d
Restart=always
TimeoutSec=10

[Install]
WantedBy=multi-user.target
```

## Configuration, Setup and Environment variables

Configure [aha-secret] using environment variables (preferred) or `config/config.yml`. For all available variables, ways to pass them, and how `RACK_ENV` (`development`, `test`, `production`) behaves, see [Setting Environment Variables]({{ '/configuration/#setting-environment-variables' | relative_url }}) and [Environments]({{ '/configuration/#environments' | relative_url }}).

When running manually from a shell, export the required environment variables before running Rake tasks or starting the server:

```bash
export RACK_ENV=production
export AHA_SECRET_BASE_URL=https://example.com
export AHA_SECRET_PERMITTED_ORIGINS=https://example.com
export AHA_SECRET_MEMCACHE_URL=localhost:11211
export AHA_SECRET_SESSION_SECRET=replace-with-a-random-secret-at-least-64-bytes-long-before-use
```

Generate `AHA_SECRET_SESSION_SECRET` once with `openssl rand -hex 64` and replace the placeholder value.

If you keep these exports in a `.env` file and load them with `source .env`, keep the `export` prefix on every line (and restrict permissions with `chmod 600 .env`). `aha-secret` does **not** load `.env` files automatically, and `source .env` requires `export` so child processes (`bundle exec rake`, `bundle exec puma`, `bundle exec rackup`) inherit the values.

{: .note }
> When passing a file to systemd via `EnvironmentFile=/var/www/aha-secret/current/.env`, use plain `KEY=value` lines **without** `export`.

## Run aha-secret manually

First install all dependencies:

```bash
bundle install
```

{: .note-title }
> SQLite 3 is used by default. To use PostgreSQL, install the optional
> PostgreSQL bundle and configure a connection as described in the [database
> documentation]({{ 'data/installation/database' | relative_url }}).

Next run a database-migration (with your environment variables exported, e.g. after `source .env`):

```bash
bundle exec rake db:migrate
```

Run application with German translation (auto-reloading on file changes via `rerun`):

```bash
AHA_SECRET_APP_LOCALE=de bundle exec rerun --no-notify --background rackup
```

----


[aha-secret]: https://github.com/aha-oida/aha-secret
[Dockerfile]: https://github.com/aha-oida/aha-secret/Dockerfile
[docker-image]: https://github.com/aha-oida/aha-secret/pkgs/container/aha-secret

