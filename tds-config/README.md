# TDS configuration bundle

This directory contains the portable, secret-free portion of the TDS VIX
configuration. The installer copies these files to `~/.vix` and backs up any
files it replaces.

The bundle deliberately excludes:

- `auth.json`, API keys, OAuth tokens, and keyring entries
- `.env` files
- sessions, threads, logs, caches, databases, and update state
- hooks and jobs containing paths specific to one machine

`credentials.env.example` is a blank template only. The installer places it
at `~/.vix/credentials.env.example`; copy it to `~/.vix/credentials.env`, fill
only the providers used on that machine, set mode `0600`, then source it before
starting VIX. The real credentials file is ignored by Git and is never copied
into a release archive.

Provision credentials separately on every machine. Open VIX, go to the Models
tab, and store each API key in the OS keychain. On a machine without a usable
keychain, VIX warns before using its mode-`0600` `auth.json` fallback.

For controlled headless environments, the custom providers can instead read:

- `KIMI_API_KEY`
- `STEPFUN_API_KEY`
- `QWEN_TOKEN_PLAN_API_KEY`
- `CLINE_PASS_API_KEY`
- `PERPLEXITY_API_KEY`
- `COMMAND_CODE_API_KEY`
- `OPENCODE_GO_API_KEY`

Environment credentials are inherited by subprocesses, including agent shell
commands and stdio MCP servers. Prefer the Models tab and OS keychain on
interactive machines.

Anthropic credentials can be configured with VIX's normal login flow. Never
commit credential values to this repository.
