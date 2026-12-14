# Known issues & gotchas

Hand-maintained. Add anything about this setup that cost you real time.

- On a fresh data directory, go-deep.nvim can answer the first completion request
  before its standard-library index is ready. Retry completion after the index
  has been created when testing standard-library auto-imports.
