---
title: Environment
parent: Development
nav_order: 1
layout: default

---

## Run dev server

```bash
bundle install
overcommit --install
bundle exec rake db:migrate
bundle exec rake serve
# or: bundle exec rackup
# or: bundle exec rerun --no-notify --background rackup
```

SQLite is used by default. To use PostgreSQL for development or tests, follow
the optional bundle and `DATABASE_URL` instructions in the [database
documentation]({{ 'data/installation/database' | relative_url }}).

## See available rake tasks

```bash
bundle exec rake -T
```

## Create migration

```bash
bundle exec rake db:create_migration NAME=[migration_name]
```

## Run console

The shell script skips execution of Rufus Scheduler.

```bash
bin/console
```

## Run specs

### End-to-End (E2E) Test Requirements

To run the E2E (feature) tests locally, you must have a Chrome or Chromium browser installed and available in your system's PATH. The test suite uses Capybara with the Cuprite driver, which launches a real browser for JavaScript-enabled tests (headless in default mode, use `SHOW_BROWSER=1` to run feature tests with UI).

**CI runners** must also use an image that includes a Chrome or Chromium executable. If the browser is not available, E2E tests will fail to start.

If you encounter errors about missing browser executables, install Chrome/Chromium or update your CI image accordingly.

```bash
RACK_ENV=test bundle exec rake db:migrate
bundle exec rspec
# OR
bundle exec rake
```

Run e2e tests with request log output:
```
SHOW_BROWSER=1 bundle exec rake
```

## Environment Variables for Development and Testing

The application uses environment variables for configuration. For a full list of environment variables, how to set them, and details on how the `development`, `test`, and `production` environments differ, see [Setting Environment Variables]({{ '/configuration/#setting-environment-variables' | relative_url }}) and [Environments]({{ '/configuration/#environments' | relative_url }}).

### Example `.env` for development

`aha-secret` does not load `.env` files automatically. When using a `.env` file in a local shell, prefix each variable with `export`:

```bash
export RACK_ENV=development
export SKIP_SCHEDULER=true
```

Load the file in your shell before running development commands (such as `bundle exec rake db:migrate` or `bundle exec rake serve`):

```bash
source .env
```

- For tests, `RACK_ENV=test` and `SKIP_SCHEDULER=true` are set automatically by `spec/spec_helper.rb` to avoid running background jobs.
- For CI, `CI=true` and other test-specific variables are set automatically.


