---

title: Configuration
permalink: /configuration/
nav_order: 4
layout: default
---

# Configuration

You can configure [aha-secret] using either environment variables or `config/config.yml`.
If both are provided, environment variables take precedence.

## Environment Variables

Environment variables are the preferred way to configure [aha-secret]. Application settings use the `AHA_SECRET_*` prefix and take precedence over `config/config.yml`.

### Setting Environment Variables

`aha-secret` reads environment variables directly from the process environment (it does **not** load `.env` files automatically). Depending on how you run the application, set them in one of the following ways:

- **Inline for a single command:**

  ```bash
  AHA_SECRET_APP_LOCALE=de bundle exec rackup -p 9292
  ```

- **Exported in the current shell:**

  ```bash
  export RACK_ENV=production
  export AHA_SECRET_BASE_URL=https://example.com
  export AHA_SECRET_PERMITTED_ORIGINS=https://example.com
  export AHA_SECRET_MEMCACHE_URL=localhost:11211
  export AHA_SECRET_SESSION_SECRET=replace-with-a-random-secret-at-least-64-bytes-long-before-use
  ```

  Generate `AHA_SECRET_SESSION_SECRET` once with `openssl rand -hex 64` and replace the placeholder value.

- **From a `.env` file in a manual shell (`source .env`):** put `export` in front of every variable (as shown above) and load the file with `source .env`. Without `export`, `source .env` only sets shell-local variables that child processes (`rake`, `rackup`, `puma`) will not inherit. (Alternatively, in bash or zsh you can load a plain `KEY=value` file with `set -a && source .env && set +a`.)
- **Docker / Docker Compose and systemd:** pass variables directly (`docker run -e ...`, Compose `environment:`, systemd `Environment=`) or via a file (`env_file: .env` / `EnvironmentFile=`). Both `env_file` and `EnvironmentFile` expect plain `KEY=value` lines **without** `export`.

{: .warning }
> Never commit `.env` files or secrets to version control (`.env` is listed in `.gitignore`). On servers, restrict file permissions with `chmod 600 .env`.

## Environments

The active runtime environment is controlled by `RACK_ENV`. It accepts `development`, `test`, or `production` and selects the corresponding sections in `config/config.yml` and `config/database.yml`, along with environment-specific runtime behavior.

When `RACK_ENV` is unset, `aha-secret` defaults to `development` (except in the official Docker image and `docker-compose.postgresql.yml`, which default to `RACK_ENV=production`).

| Aspect | `development` | `test` | `production` |
|--------|---------------|--------|--------------|
| Purpose | Local development and debugging | Running the RSpec and Capybara/Cuprite test suite | Live deployments serving users |
| How it is selected | Default when `RACK_ENV` is unset, or `RACK_ENV=development` | Set automatically by `spec/spec_helper.rb`, or `RACK_ENV=test` for Rake tasks | `RACK_ENV=production` (default in Docker image) |
| Default database (`config/database.yml`) | `db/database/development.sqlite3` | `db/database/test.sqlite3` | `db/database/production.sqlite3` (or PostgreSQL via `DATABASE_URL` / `DATABASE_*`) |
| SQL query logging | Logged to stdout when `RACK_ENV=development` is set | Disabled | Disabled |
| Debugging and assets | Loads `debug` gem; Sprockets debug mode enabled; detailed Sinatra error pages | `debug` gem not loaded; Sprockets debug mode disabled | `debug` gem not loaded; Sprockets debug mode disabled; production error handling |
| Startup migration check | Enabled (exits if migrations are pending) | Skipped on boot (`spec_helper.rb` runs migrations before loading models) | Enabled (exits if migrations are pending) |
| Background cleanup (`Rufus::Scheduler`) | Enabled unless `SKIP_SCHEDULER=true` | Disabled automatically (`SKIP_SCHEDULER=true`) | Enabled unless `SKIP_SCHEDULER=true` |
| Rate limiting (`Rack::Attack`) | Active when `AHA_SECRET_MEMCACHE_URL` is set; `localhost` (`127.0.0.1`, `::1`) is safelisted | Disabled by default in `spec_helper.rb`; `localhost` is **not** safelisted so rate-limit tests can trigger throttling | Active when `AHA_SECRET_MEMCACHE_URL` is set (recommended); `localhost` is safelisted (forward real client IPs via reverse proxy) |

- **`development`**: Intended for local work on `localhost` (HTTP works for the browser WebCrypto API on `localhost`). Set `RACK_ENV=development` (or start via `bundle exec rake serve`) to enable SQL query logging to stdout. See [Development Environment]({{ 'data/development/environment' | relative_url }}) for local commands.
- **`production`**: Intended for live deployments. Set `RACK_ENV=production` explicitly for manual installs, serve over HTTPS with a strong random `AHA_SECRET_SESSION_SECRET` and `AHA_SECRET_PERMITTED_ORIGINS`, and configure Memcached plus reverse-proxy client IP headers for rate limiting. In `config/database.yml`, the `DATABASE_ADAPTER` / `DATABASE_*` variables apply only to the `production` section (`DATABASE_URL` works in all environments). Footer version display is off by default (`display_version: false`), and manual production installs can omit dev/test gems with `bundle config set --local without 'development test'`.
- **`test`**: Intended for automated tests (`bundle exec rspec` / `bundle exec rake`). `spec/spec_helper.rb` forces `RACK_ENV=test` and `SKIP_SCHEDULER=true`, runs migrations automatically, and truncates the test database between examples via `DatabaseCleaner` — never point `DATABASE_URL` at real data when running tests. For Rake database tasks against the test database, pass `RACK_ENV=test` explicitly (for example `RACK_ENV=test bundle exec rake db:migrate`).

## Configuration Tiers

The application requires different types of configuration:

### **Tier 1: System-Required Variables**
These 9 variables are essential for the application to function. All have sensible defaults defined in `config/config.yml`:
- `base_url`, `rate_limit`, `rate_limit_period`, `cleanup_schedule`, `default_locale`, `max_msg_length`, `session_secret`, `memcache_url`, and `custom`

**Impact if missing:** Application will fail to start.

### **Tier 2: Production-Required Security Setup**
These settings are required for a working production setup:
- HTTPS (SSL/TLS) — required because the browser WebCrypto API only works in secure contexts (except `localhost`)
- `permitted_origins` — required in production for Rack::Protection origin checks and bandwidth-limitation related protection behavior

**Impact if missing:** Encryption flows can fail in browsers (without HTTPS), and origin protection behavior is not configured as intended (without `permitted_origins`).

### **Tier 3: Production Best Practices**
These variables should be customized for production deployments:
- `session_secret` — Should be a long, random string (not a default)
- `rate_limit` and `rate_limit_period` — Tune to your traffic expectations
- `base_url` — Update if deployed at a non-root path
- `cleanup_schedule` — Adjust cleanup frequency based on data volume

**Impact if not customized:** Application runs with defaults, but may be insecure or inefficient.

### **Tier 4: Optional Features**
These variables enable specific features or customizations:
- `display_version` — Show version in footer
- `random_secret_*` — Random secret generation options
- `custom.*` — UI customization options

**Impact if missing:** Features are disabled or use defaults.

---

The following environment variables can be set to configure the application:

| Variable       | Description | Default |
|----------------|-------------|---------|
| AHA_SECRET_BASE_URL | Set base-url of Website.  | / |
| AHA_SECRET_PERMITTED_ORIGINS | CORS/CSRF allowed origins | *(none)* |
| AHA_SECRET_SESSION_SECRET | Set custom session-secret | random |
| AHA_SECRET_MEMCACHE_URL | Set a memcache-server and enable rack-attack | empty (disable rack-attack) |
| AHA_SECRET_APP_LOCALE | Set the locale for the application | *(none)* |

## Complete Environment Variables Reference

The following environment variables can be used to configure **aha-secret**. See [Setting Environment Variables](#setting-environment-variables) for how to pass them in a shell, `.env` file, Docker Compose, or systemd.

| Variable | Description | Default | Config.yml Key | Notes |
|----------|-------------|---------|----------------|-------|
| `AHA_SECRET_BASE_URL` | Set base-url of Website. | / | `base_url` | [REQUIRED] [RECOMMENDED] |
| `AHA_SECRET_MEMCACHE_URL` | Memcache server URL for rate limiting and caching | *(none)* | `memcache_url` | [REQUIRED] [RECOMMENDED] Enables Rack::Attack. Example: `localhost:11211` |
| `AHA_SECRET_SESSION_SECRET` | Secret for session encryption | Random | `session_secret` | [REQUIRED] [RECOMMENDED] Must be long, random string for production |
| `AHA_SECRET_CLEANUP_SCHEDULE` | Cron/interval for background cleanup | `10m` | `cleanup_schedule` | [REQUIRED] [RECOMMENDED] Example: `1h`, `5m` |
| `AHA_SECRET_RATE_LIMIT` | Requests per period per IP | `65` | `rate_limit` | [REQUIRED] [RECOMMENDED] Tune based on traffic. Used by Rack::Attack |
| `AHA_SECRET_RATE_LIMIT_PERIOD` | Rate limit period (seconds) | `60` | `rate_limit_period` | [REQUIRED] Used by Rack::Attack |
| `AHA_SECRET_DEFAULT_LOCALE` | Default locale | `en` | `default_locale` | [REQUIRED] |
| `AHA_SECRET_MAX_MSG_LENGTH` | Max message length | `20000` | `max_msg_length` | [REQUIRED] |
| `AHA_SECRET_DISPLAY_VERSION` | Display version in footer | `false` | `display_version` | [OPTIONAL] Set to `true` to show version |
| `AHA_SECRET_PERMITTED_ORIGINS` | CORS/CSRF allowed origins | *(none)* | `permitted_origins` | [REQUIRED FOR PRODUCTION] See [Permitted Origins documentation](#permitted-origins) |
| `AHA_SECRET_APP_LOCALE` | Force app locale | *(none)* | *(none)* | [OPTIONAL] Overrides default_locale when set |
| `RACK_ENV` | Rack environment (`development`, `test`, `production`) | `development` | *(none)* | [RECOMMENDED] Use `production` for deployment, `test` for tests. See [Environments](#environments) |
| `DATABASE_URL` | Complete database connection URL | SQLite database for the environment | `config/database.yml` | [OPTIONAL] Takes precedence over `config/database.yml`; recommended for PostgreSQL. See [Database]({{ 'data/installation/database' | relative_url }}) |
| `DATABASE_ADAPTER` | Production database adapter | `sqlite3` | `config/database.yml` | [OPTIONAL] Use `postgresql` with the optional PostgreSQL bundle |
| `DATABASE_NAME` | Production database name | `db/database/production.sqlite3` | `config/database.yml` | [OPTIONAL] PostgreSQL database name when not using `DATABASE_URL` |
| `DATABASE_HOST` | Production PostgreSQL host | `localhost` | `config/database.yml` | [OPTIONAL] PostgreSQL only |
| `DATABASE_PORT` | Production PostgreSQL port | `5432` | `config/database.yml` | [OPTIONAL] PostgreSQL only |
| `DATABASE_USERNAME` | Production PostgreSQL username | `postgres` | `config/database.yml` | [OPTIONAL] PostgreSQL only |
| `DATABASE_PASSWORD` | Production PostgreSQL password | *(empty)* | `config/database.yml` | [OPTIONAL] Store as a deployment secret |
| `SKIP_SCHEDULER` | Disable background scheduler (Rufus) | *(none)* | *(none)* | [OPTIONAL] Set to `true` in test/CI |
| `COVERAGE` | Enable code coverage (SimpleCov) | *(none)* | *(none)* | [OPTIONAL] Used in test/CI |
| `CI` | Set automatically in CI | *(none)* | *(none)* | [OPTIONAL] Used to enable CI-specific logic |
| `SHOW_BROWSER` | Show browser in e2e tests | *(none)* | *(none)* | [OPTIONAL] Set to `true` to see browser window |

### Removed Legacy Variables

- `MEMCACHE`, `SESSION_SECRET`, `APP_LOCALE`, `URL`, and `PERMITTED_ORIGINS` are no longer supported.
- If set, the application prints a deprecation warning and ignores them.

## Creating a config.yml File

The application can use a `config/config.yml` file for configuration instead of environment variables. This is useful for static deployments or when you prefer file-based configuration.

### Sample config.yml

```yaml
---
default: &common_settings
  rate_limit: 65
  rate_limit_period: 60  # in seconds
  cleanup_schedule: "10m"
  base_url: "/"
  default_locale: "en"
  max_msg_length: 20000
  session_secret: "your-secret-key-here"
  memcache_url: "localhost:11211"
  permitted_origins: "http://localhost"
  display_version: false  # Set to true to display version in footer
  custom:
    stylesheet: true
    html_title: false
    html_title_string: "Share secrets encrypted"
    meta_description: false
    meta_description_string: "Share secrets encrypted"
    meta_description_keywords: "Share, Secrets, Encrypted"
    footer: false
    footer_string: '<p>Custom footer <a href="https://example.com">link</a></p>'

development:
  <<: *common_settings
  session_secret: "dev-secret"
  memcache_url: ""
  permitted_origins: "http://localhost:9292"

production:
  <<: *common_settings
  session_secret: "CHANGE-THIS-TO-A-SECURE-RANDOM-STRING"
  memcache_url: "memcached:11211"
  permitted_origins: "http://localhost"
  display_version: false  # Don't display version in production for security

test:
  <<: *common_settings
  session_secret: "test-secret"
  memcache_url: ""
  permitted_origins: ""
  max_msg_length: 1000
```

### Configuration Notes

- **session_secret**: Should be a long, random string for production
- **memcache_url**: Leave empty to disable rate limiting, or set to your memcache server
- **display_version**: Shows application version in footer. Set to `false` in production for security
- **Environment-specific sections**: Override common settings per environment
- **custom**: Configure UI customization options

### HTTPS / SSL Requirement

For production, serve the application over HTTPS (SSL/TLS). The browser WebCrypto API requires a secure context and is only available on non-HTTPS origins for `localhost`.

Without HTTPS in production, client-side encryption/decryption flows will not work reliably.

#### Permitted Origins

`AHA_SECRET_PERMITTED_ORIGINS` controls which origins are allowed to access the application and protects against CORS and CSRF attacks.

**Format:** Comma-separated list of allowed origins, or leave empty/unset (default) to disable origin checking.

**Examples:**

```bash
# Single origin (typical for production)
AHA_SECRET_PERMITTED_ORIGINS=https://example.com

# Multiple origins
AHA_SECRET_PERMITTED_ORIGINS=https://example.com,https://www.example.com

# Local development
AHA_SECRET_PERMITTED_ORIGINS=http://localhost:9292,http://localhost:3000

# Wildcard (not recommended for production)
AHA_SECRET_PERMITTED_ORIGINS=*
```

In `config/config.yml`:

```yaml
permitted_origins: "https://example.com,https://www.example.com"
```

**Note:** For production, this value should be treated as required. Set it to your domain(s) so Rack::Protection origin checks and bandwidth-limitation related protection behavior are applied as intended.

### Precedence and Override Logic

- Environment variables override values in `config/config.yml`.
- If neither is set, built-in defaults are used.
- Legacy non-`AHA_SECRET_*` ENV vars are ignored with a warning.

### Test/CI-Specific Variables

- `SKIP_SCHEDULER` is set to `true` in test/CI to disable background jobs.
- `COVERAGE`, `CI`, and `SHOW_BROWSER` are used for test and CI configuration.

### Disabling Background Jobs

Set `SKIP_SCHEDULER=true` to prevent Rufus::Scheduler from running background jobs (e.g., in test or CI environments).

## Custom Style

The application can be customized by changing the following files:

- 'config/config.yml' - set 'custom_stylesheet' to true
- 'public/stylesheets/custom.css' - add your custom CSS overrides here

See the file 'public/stylesheets/application.css' for defined css classes you could simply overwrite.

You can even add your own logo by copying a logo to the 'public' folder and setting a background image in the 'public/stylesheets/custom.css' file.

Example:

```css
div#logo {
  width: 200px;
  height: 40px;
  background-image: url('logo.png');
  position: fixed;
  left:5px;
  top:5px;
  max-width:100%;
  background-repeat: no-repeat;
}
```

## Reverse-Proxy

The following nginx-config example can be used for a reverse-proxy:

```
server {
	root /var/www/html;

	# Add index.php to the list if you are using PHP
	index index.html index.htm index.nginx-debian.html;
    server_name <YOUR_DOMAIN>;


	location / {
        # USE THE FOLLOWING HEADERS TO PROVIDE THE
        # REAL IP SO THAT RATELIMIT WORKS PROPERLY
        proxy_set_header  X-Real-IP $remote_addr;
        proxy_set_header  X-Forwarded-Proto https;
        proxy_set_header  X-Forwarded-For $remote_addr;
        proxy_set_header  X-Forwarded-Host $remote_addr;
        proxy_pass http://127.0.0.1:9292;
	}

    listen [::]:443 ssl http2;
    listen *:443 ssl http2;
    ssl_certificate <PATH_TO_YOUR_CERTIFICATE>;
    ssl_certificate_key <PATH_TO_YOUR_PRIVATE_KEY>;
    ssl_dhparam <PATH_TO_YOUR_DHPARAMS>;

    # HSTS
    add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;
}
```
----

[aha-secret]: https://github.com/aha-oida/aha-secret
