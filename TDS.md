# VIX TDS distribution

This repository pins the VIX program to upstream v0.5.6 commit
`59f1a3dc2021af8bced5dcd4d874e54b9b50afee` and adds a secret-free copy of the
TDS portable configuration.

The distribution version is `v0.5.6-tds.4`. The `vix` and `vixd` binaries must
always come from the same distribution because VIX enforces an exact version
match between client and daemon.

## Install a published binary

Download the archive for the machine from the
[v0.5.6-tds.4 release](https://github.com/0-CYBERDYNE-SYSTEMS-0/vix-tds/releases/tag/v0.5.6-tds.4),
then verify the downloaded archive before extracting it:

```bash
shasum -a 256 -c vix-tds-*.tar.gz.sha256
gh attestation verify vix-tds-*.tar.gz \
  --repo 0-CYBERDYNE-SYSTEMS-0/vix-tds
tar -xzf vix-tds-*.tar.gz
cd vix-tds-v0.5.6-tds.4-*
./install.sh
```

On Linux, use `sha256sum -c` instead of `shasum -a 256 -c`.

The installer:

1. installs `vix` and `vixd` into `~/.local/bin`;
2. backs up an existing `providers.json`, `settings.json`, or `state.json`;
3. installs the portable TDS configuration into `~/.vix`;
4. verifies the binary version and installed configuration.

Add `~/.local/bin` to `PATH` if it is not already there:

```bash
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
source ~/.zshrc
```

On Bash-based Linux machines, put the same line in `~/.bashrc` instead.

## Install from this repository

This path requires Go 1.26 and a C compiler:

```bash
git clone https://github.com/0-CYBERDYNE-SYSTEMS-0/vix-tds.git
cd vix-tds
git checkout v0.5.6-tds.4
./script/install-tds.sh
```

## Provision credentials

Credentials are intentionally not in GitHub. On each machine, open `vix`, go
to the Models tab, and store the login or API key for the provider you use in
the OS keychain. The custom providers can also read the environment variables
listed in [`tds-config/README.md`](tds-config/README.md), but environment
credentials are inherited by subprocesses and are not the recommended
interactive-machine setup.

Do not copy `auth.json` or commit API keys. If a provider uses the OS keychain,
authenticate separately on each machine.

## Start and verify

```bash
vix daemon stop
vix daemon start
vix daemon status
vix --version
```

Expected version:

```text
vix v0.5.6-tds.4
```

To start the daemon automatically when that machine logs in:

```bash
vix daemon install
```

VIX prints the service definition and asks for confirmation before installing
it.

## Custom binary location

The binary directory can be changed:

```bash
VIX_TDS_BIN_DIR="$HOME/tools/vix" ./script/install-tds.sh
```

The portable configuration always installs into `~/.vix`, which is the
directory used by `vixd`.

The installed configuration contains no credentials. See
[`tds-config/README.md`](tds-config/README.md) for the complete exclusion list.
