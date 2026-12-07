---
title: Database
parent: Installation
nav_order: 2
layout: default
---

# Database

aha-secret uses SQLite 3 by default. PostgreSQL is available as an optional
backend for installations that already use or operate a PostgreSQL server.
Changing the database setting does not copy existing secrets from the old
database.

## SQLite

The normal bundle installs the SQLite adapter:

```bash
bundle install
bundle exec rake db:migrate
```

The development and test databases are stored below `db/database/`. In
production, persist `/usr/src/app/db/database` with a volume when running the
container:

```bash
docker run --rm -v ahadb:/usr/src/app/db/database aha-secret
```

## PostgreSQL

PostgreSQL is optional. Its `pg` gem is in an optional Bundler group, so
SQLite-only installations do not install it.

Enable the PostgreSQL group when installing and running the application:

```bash
export BUNDLE_WITH=postgresql
bundle install
```

The database must already exist. Its user must be able to connect and create or
alter tables while migrations run.

For example, a local PostgreSQL administrator can create a database owned by
the installation user:

```sql
CREATE USER aha_secret WITH PASSWORD 'change-me';
CREATE DATABASE aha_secret OWNER aha_secret;
```

Managed PostgreSQL services may require these steps through their web
interface instead.

### Connect to an existing server

`DATABASE_URL` is the recommended configuration method. It is read in all
environments and takes precedence over `config/database.yml`.

For a local PostgreSQL server using the current Unix/macOS user and a socket:

```bash
export DATABASE_URL='postgres:///aha_secret'
```

Choose `RACK_ENV` separately for the deployment: omit it for local development,
or set `RACK_ENV=production` when running the production environment.

To use explicit IPv4 localhost access:

```bash
export DATABASE_URL='postgres://aha_secret:password@127.0.0.1:5432/aha_secret'
```

To connect to a remote or managed server:

```bash
export DATABASE_URL='postgres://aha_secret:password@db.example.com:5432/aha_secret?sslmode=require'
```

Percent-encode reserved characters in the URL username or password. Store real
credentials in the deployment platform's secret store, not in source control.
Use the TLS options required by the PostgreSQL provider.

Apply the migrations and start aha-secret from the same shell:

```bash
export BUNDLE_WITH=postgresql
bundle exec rake db:migrate
bundle exec rackup
```

Run `bundle exec rake db:migrate` after upgrades whenever migrations are
included.

### Individual connection variables

Instead of `DATABASE_URL`, production can also be configured with:

```bash
export DATABASE_ADAPTER=postgresql
export DATABASE_NAME=aha_secret
export DATABASE_USERNAME=aha_secret
export DATABASE_PASSWORD=change-me
export DATABASE_HOST=127.0.0.1
export DATABASE_PORT=5432
```

### Localhost and container networking

The database hostname is resolved from the machine or container running
aha-secret:

| Hostname | Use |
|----------|-----|
| `localhost` | Same host; may resolve through IPv6 `::1` or IPv4 `127.0.0.1` |
| `127.0.0.1` | Explicit IPv4 loopback address on the same host |
| `postgres` | A Docker Compose service named `postgres` |
| `host.docker.internal` | The container host in supported desktop Docker environments |
| `db.example.com` | A remote, managed, or otherwise network-accessible server |

Inside a container, `localhost` and `127.0.0.1` refer to that container, not
the Docker host or another container.

## PostgreSQL with Docker Compose

From a checkout of aha-secret, use the PostgreSQL Compose file to build an
application image with the PostgreSQL dependency group and run PostgreSQL in a
separate container. First, create the `.env` file described in the
[Docker Compose instructions]({{ 'data/installation/docker-compose' | relative_url }})
and add a strong, unique password:

```bash
POSTGRES_PASSWORD=change-me
```

Do not set `DATABASE_URL` in `.env`, because it takes precedence over the
PostgreSQL connection settings in the Compose file.

Build and start the services:

```bash
docker compose -f docker-compose.postgresql.yml up --build -d
```

Compose waits for PostgreSQL to be ready; aha-secret runs its migrations on
startup. The `postgres_data` volume persists the database. Keep this volume
when stopping or upgrading the services, and back it up regularly. Changing
`POSTGRES_PASSWORD` later does not change the password in an existing database;
update the database user password as well.

{: .warning }
> `docker-compose.yml` (SQLite) and `docker-compose.postgresql.yml` (PostgreSQL)
> are alternatives; use only one of them. They store data in different volumes
> (`ahadb` and `postgres_data`), so switching from one to the other starts with
> an empty database. Existing secrets are not migrated. Keep the old volume
> until you are sure you no longer need it.

## Development and tests

To develop or run the test suite with PostgreSQL, use separate databases:

```bash
createdb aha_secret_development
createdb aha_secret_test

BUNDLE_WITH=postgresql \
DATABASE_URL=postgres:///aha_secret_development \
bundle exec rake db:migrate

BUNDLE_WITH=postgresql \
DATABASE_URL=postgres:///aha_secret_test \
bundle exec rspec
```

The test suite cleans its configured database between examples. Do not point
tests at a database containing data you need to retain.
