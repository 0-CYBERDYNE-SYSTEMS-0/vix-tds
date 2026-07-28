# TDS configuration bundle

This directory contains the portable, secret-free portion of the TDS VIX
configuration. The installer copies these files to `~/.vix` and backs up any
files it replaces.

The bundle deliberately excludes:

- `auth.json`, API keys, OAuth tokens, and keyring entries
- `.env` files
- sessions, logs, caches, databases, and update state
- hooks and jobs containing paths specific to one machine

Provision credentials separately on every machine. The custom providers look
for these environment variables:

- `KIMI_API_KEY`
- `STEPFUN_API_KEY`
- `QWEN_TOKEN_PLAN_API_KEY`
- `CLINE_PASS_API_KEY`
- `PERPLEXITY_API_KEY`
- `COMMAND_CODE_API_KEY`
- `OPENCODE_GO_API_KEY`

Anthropic credentials can be configured with VIX's normal login flow. Never
commit credential values to this repository.
