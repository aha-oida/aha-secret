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

Environment variables are the preferred override mechanism. Use the `AHA_SECRET_*` variables.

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
- `allowlist`, `blocklist`, `trusted_proxies` — IP-based access restrictions and trusted reverse proxies for creating and reading secrets

**Impact if missing:** Features are disabled or use defaults.

---

The following environment variables can be set to configure the application:

| Variable       | Description | Default |
|----------------|-------------|---------|
| AHA_SECRET_BASE_URL | Set base-url of Website.  | / |
| AHA_SECRET_PERMITTED_ORIGINS | CORS/CSRF allowed origins | *(none)* |
| AHA_SECRET_SESSION_SECRET | Set custom session-secret | random |
| AHA_SECRET_MEMCACHE_URL | Set a memcache server and enable rate limiting | empty (disable rate limiting) |
| AHA_SECRET_APP_LOCALE | Set the locale for the application | *(none)* |

## Complete Environment Variables Reference

The following environment variables can be used to configure **aha-secret**. Most can be set in your shell, `.env` file, or via your deployment platform.

| Variable | Description | Default | Config.yml Key | Notes |
|----------|-------------|---------|----------------|-------|
| `AHA_SECRET_BASE_URL` | Set base-url of Website. | / | `base_url` | [REQUIRED] [RECOMMENDED] |
| `AHA_SECRET_MEMCACHE_URL` | Memcache server URL for rate limiting and caching | *(none)* | `memcache_url` | [RECOMMENDED] Enables rate limiting. Example: `localhost:11211` |
| `AHA_SECRET_SESSION_SECRET` | Secret for session encryption | Random | `session_secret` | [REQUIRED] [RECOMMENDED] Must be long, random string for production |
| `AHA_SECRET_CLEANUP_SCHEDULE` | Cron/interval for background cleanup | `10m` | `cleanup_schedule` | [REQUIRED] [RECOMMENDED] Example: `1h`, `5m` |
| `AHA_SECRET_RATE_LIMIT` | Requests per period per IP | `65` | `rate_limit` | [REQUIRED] [RECOMMENDED] Tune based on traffic. Used by Rack::Attack |
| `AHA_SECRET_RATE_LIMIT_PERIOD` | Rate limit period (seconds) | `60` | `rate_limit_period` | [REQUIRED] Used by Rack::Attack |
| `AHA_SECRET_DEFAULT_LOCALE` | Default locale | `en` | `default_locale` | [REQUIRED] |
| `AHA_SECRET_MAX_MSG_LENGTH` | Max message length | `20000` | `max_msg_length` | [REQUIRED] |
| `AHA_SECRET_DISPLAY_VERSION` | Display version in footer | `false` | `display_version` | [OPTIONAL] Set to `true` to show version |
| `AHA_SECRET_PERMITTED_ORIGINS` | CORS/CSRF allowed origins | *(none)* | `permitted_origins` | [REQUIRED FOR PRODUCTION] See [Permitted Origins documentation](#permitted-origins) |
| `AHA_SECRET_APP_LOCALE` | Force app locale | *(none)* | *(none)* | [OPTIONAL] Overrides default_locale when set |
| `AHA_SECRET_ALLOWLIST` | IP allowlist as a JSON array | `[]` | `allowlist` | [OPTIONAL] See [IP access lists](#ip-access-lists) |
| `AHA_SECRET_BLOCKLIST` | IP blocklist as a JSON array | `[]` | `blocklist` | [OPTIONAL] See [IP access lists](#ip-access-lists) |
| `AHA_SECRET_TRUSTED_PROXIES` | Trusted reverse-proxy IPs/CIDRs as a JSON array | `[]` | `trusted_proxies` | [OPTIONAL] See [IP access lists](#ip-access-lists) |
| `RACK_ENV` | Rack environment | `development` | *(none)* | [RECOMMENDED] Use `production` for deployment, `test` for tests |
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
  allowlist: []
  blocklist: []
  trusted_proxies: []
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

## IP Access Lists

You can restrict who is allowed to **create** secrets, **read** secrets, or **both** by IPv4/IPv6 address or CIDR range using `allowlist`, `blocklist`, and `trusted_proxies`.

- Works independently of Memcached and rate limiting (`memcache_url` can stay empty).
- Blocked browser requests (`GET`/`HEAD`) return HTTP `403` with a localized error page; blocked API/AJAX requests (`POST`/`PATCH`) return HTTP `403` JSON (`{"msg": "..."}`) without creating or deleting secrets.
- Static assets (`/stylesheets/*`, `/javascripts/*`, `/images/*`, `/favicon.ico`) are never blocked so the `403` page renders properly.

### How Rules Are Evaluated

Each rule entry targets an operation via its `type` field:

| `type` | Covered endpoints | Notes |
|--------|-------------------|-------|
| `create` | `GET /`, `HEAD /`, `POST /` | Creating new secrets |
| `read` | `GET /bins/:id`, `HEAD /bins/:id`, `PATCH /bins/:id/reveal` | Viewing and revealing existing secrets |
| `both` *(default)* | All `create` and `read` endpoints | Used automatically when `type` is omitted |

For every request to a `create` or `read` endpoint, the matching rules (`type` equals that operation or `both`) are evaluated in this exact order:

1. **No matching rules in either list** → **Allowed** (unrestricted default).
2. **Client IP cannot be parsed as a single IP** → **Blocked (`403`)** (fail-closed).
3. **Client IP matches any `blocklist` entry** → **Blocked (`403`)** — **`blocklist` always wins over `allowlist`**.
4. **`allowlist` has at least one matching entry for that operation** → **Allowed only if the client IP matches**; all other IPs are **Blocked (`403`)**.
5. **Otherwise** → **Allowed**.

{: .note }
> - **`create` and `read` are independent:** Adding an `allowlist` entry with `type: create` restricts *only* secret creation; `read` stays open to everyone unless you also add a `read` or `both` rule.
> - **Dual-stack IPv4/IPv6:** IPv4-mapped IPv6 addresses (such as `::ffff:192.0.2.1`) are automatically normalized to IPv4, so IPv4 rules match dual-stack sockets.
> - **Localhost is NOT exempt:** Unlike rate limiting, IP access lists also apply to `127.0.0.1` and `::1`.

### Step-by-Step Setup

#### Step 1: Choose YAML (`config/config.yml`) or Environment Variables

| Setting | `config/config.yml` Key | Environment Variable | Value Format | Default |
|---------|-------------------------|----------------------|--------------|---------|
| Allowlist | `allowlist` | `AHA_SECRET_ALLOWLIST` | Array of `{"ip": "<IP or CIDR>", "type": "<create, read, or both>"}` (`type` optional) | `[]` |
| Blocklist | `blocklist` | `AHA_SECRET_BLOCKLIST` | Array of `{"ip": "<IP or CIDR>", "type": "<create, read, or both>"}` (`type` optional) | `[]` |
| Trusted proxies | `trusted_proxies` | `AHA_SECRET_TRUSTED_PROXIES` | Array of `"<IP or CIDR>"` **strings** (not objects) | `[]` |

Keep these rules in mind before editing:

- **ENV replaces YAML completely:** Setting `AHA_SECRET_ALLOWLIST` replaces the entire YAML `allowlist` (lists are never merged).
- **Use `'[]'`, never `""`:** To clear a YAML list with an environment variable, set it to `'[]'`. Setting an empty string (`""`) causes startup to fail with a JSON parse error.
- **Fail-fast startup validation:** Malformed JSON, unknown keys (e.g. typos like `types`), invalid `type` values, or invalid IP/CIDR strings prevent the application from starting so it never runs silently unprotected.
- **Restart required:** Restart **aha-secret** after changing any of these settings.

#### Step 2: Configure `trusted_proxies` If Running Behind a Reverse Proxy

{: .warning }
> By default, `trusted_proxies` is empty (`[]`), which means **aha-secret** evaluates rules against `REMOTE_ADDR` only and ignores `Forwarded` and `X-Forwarded-For`.
>
> If **aha-secret** runs behind nginx, Caddy, Traefik, Apache, or a Docker reverse proxy and you leave `trusted_proxies` empty, **every request appears to come from the proxy's IP** (such as `127.0.0.1` or the Docker bridge IP), not the real client IP.

If you deploy behind a reverse proxy, complete **all three** checks:

1. **List only your proxy IP(s) or proxy subnet** in `trusted_proxies` / `AHA_SECRET_TRUSTED_PROXIES` (for example `["127.0.0.1", "::1"]` for a reverse proxy on the same host, or the reverse proxy's container IP / Docker bridge CIDR). Never put `0.0.0.0/0` or end-user subnets in `trusted_proxies`.
2. **Overwrite both `Forwarded` and `X-Forwarded-For` on the proxy** so clients cannot spoof their IP. Rack prefers a non-empty `Forwarded` header over `X-Forwarded-For`, so clear `Forwarded` if you use `X-Forwarded-For` (see the [Reverse-Proxy](#reverse-proxy) nginx example below).
3. **Block direct access to the app port** (for example bind to `127.0.0.1:9292` or an internal Docker network) so untrusted clients cannot bypass the reverse proxy.

When a request arrives from a trusted proxy, **aha-secret** walks the forwarded address chain right-to-left and picks the rightmost address that is not in `trusted_proxies`. Note that multiple users behind a shared NAT or corporate VPN share one external IP and cannot be distinguished individually.

#### Step 3: Copy and Adapt a Recipe

**1. Internal-only creation, public reading (`config/config.yml`)**

Anyone with a secret link can read it, but only your office/VPN subnet or specific IPs can create new secrets:

```yaml
production:
  <<: *common_settings
  allowlist:
    - ip: 192.168.0.0/24
      type: create
    - ip: 10.10.0.5
      type: create
  blocklist: []
  trusted_proxies:
    - 127.0.0.1
    - "::1"
```

**2. Private instance (restrict both create and read, IPv4 + IPv6)**

Omitting `type` defaults to `both`:

```yaml
production:
  <<: *common_settings
  allowlist:
    - ip: 10.0.0.0/8
    - ip: 2001:db8::/32
      type: both
  blocklist: []
```

**3. Allow a subnet, but block specific IPs (`blocklist` wins over `allowlist`)**

```yaml
production:
  <<: *common_settings
  allowlist:
    - ip: 192.168.0.0/24
      type: create
  blocklist:
    - ip: 192.168.0.42
      type: create
    - ip: 203.0.113.10 # blocks both create and read
```

**4. Public instance with specific IPs or ranges blocked**

```yaml
production:
  <<: *common_settings
  allowlist: []
  blocklist:
    - ip: 198.51.100.0/24
      type: create
    - ip: 2001:db8:bad::/48
      type: read
```

**5. Disable creating (or reading) for all IPs**

Block both `0.0.0.0/0` (all IPv4) and `::/0` (all IPv6) for the target operation:

```yaml
production:
  <<: *common_settings
  allowlist: []
  blocklist:
    - ip: 0.0.0.0/0
      type: create
    - ip: "::/0"
      type: create
```

**6. Environment variables (`.env` / `docker-compose.yml`)**

In shell or `.env` (wrap the JSON array in single quotes):

```sh
AHA_SECRET_ALLOWLIST='[{"ip":"192.168.0.0/24","type":"create"},{"ip":"2001:db8::/32","type":"create"}]'
AHA_SECRET_BLOCKLIST='[{"ip":"192.168.0.42"}]'
AHA_SECRET_TRUSTED_PROXIES='["127.0.0.1","::1"]'
```

In `docker-compose.yml`:

```yaml
environment:
  AHA_SECRET_ALLOWLIST: '[{"ip":"192.168.0.0/24","type":"create"}]'
  AHA_SECRET_BLOCKLIST: '[{"ip":"192.168.0.42","type":"both"}]'
  AHA_SECRET_TRUSTED_PROXIES: '["127.0.0.1","::1"]'
```

#### Step 4: Verify Before Relying on the Rules

After restarting the application, run these quick checks:

1. **Confirm clean startup:** Check container/app logs to verify there are no `ArgumentError` messages during boot.
2. **Test an allowed IP:** Confirm `GET /` returns `200 OK` (and `GET /bins/<id>` if reading is allowed).
3. **Test a blocked IP:** Confirm `GET /` returns `403 Forbidden` with the forbidden HTML page, and `POST /` returns `403 Forbidden` JSON (`{"msg": "..."}`):
   ```sh
   curl -i https://your-domain.example/
   curl -i -X POST https://your-domain.example/
   ```
4. **Test header spoofing (reverse-proxy setups):** From a blocked/external IP, send a forged `X-Forwarded-For` or `Forwarded` header with an allowlisted IP and verify the request is still rejected with `403`:
   ```sh
   curl -i -H "X-Forwarded-For: 192.168.0.10" -H "Forwarded: for=192.168.0.10" https://your-domain.example/
   ```

### Troubleshooting IP Access Lists

| Symptom | Likely Cause | Fix |
|---------|--------------|-----|
| App fails to start (`must be a JSON array`, `invalid ip`, `invalid type`, or `must contain an ip and optional type`) | Malformed JSON, empty string `""` in ENV, typo in key/type, or objects used in `trusted_proxies` | Use valid JSON arrays, `'[]'` instead of `""`, only `ip` and `type` (`create`/`read`/`both`) for lists, and plain IP/CIDR strings for `trusted_proxies`. |
| Every user is blocked (or allowed) behind nginx/Traefik/Docker | `trusted_proxies` is empty or does not match the proxy's `REMOTE_ADDR`, or the proxy does not overwrite `Forwarded`/`X-Forwarded-For` | Add the proxy IP/CIDR to `trusted_proxies` and ensure the proxy overwrites both `Forwarded` and `X-Forwarded-For`. |
| Changes in `config/config.yml` have no effect | Corresponding `AHA_SECRET_*` ENV variable is set, or the app was not restarted | Unset the ENV variable (or update it instead) and restart the application. |
| Reading is still public after setting `allowlist` | Entries use `type: create`, which does not restrict `read` | Change `type` to `both` (or omit `type`), or add separate `type: read` allowlist entries. |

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
        proxy_set_header  Forwarded "";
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

{: .note }
> If you use [IP Access Lists](#ip-access-lists) with this nginx setup, add `127.0.0.1` (and `::1` if applicable) to `trusted_proxies` / `AHA_SECRET_TRUSTED_PROXIES`. Notice that `proxy_set_header Forwarded "";` and `proxy_set_header X-Forwarded-For $remote_addr;` overwrite client-supplied forwarding headers so clients cannot spoof their IP.

----

[aha-secret]: https://github.com/aha-oida/aha-secret
