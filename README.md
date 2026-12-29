# dolphin-tool-releases

Prebuilt binaries of `dolphin-tool`, [Dolphin](https://dolphin-emu.org)'s command-line tool for disc
images (convert between ISO, GCZ, WIA and RVZ; verify; read headers; extract), built by this
repository's CI from pinned commits of [dolphin-emu/dolphin](https://github.com/dolphin-emu/dolphin),
published as GitHub releases that [mise](https://mise.jdx.dev)'s `github:` backend can install.

```sh
mise use github:vic1707/dolphin-tool-releases@2612
```

| asset | built on |
|---|---|
| `dolphin-tool-v<ver>-linux-x86_64.tar.gz` | ubuntu-24.04, in Alpine, statically linked (musl) |
| `dolphin-tool-v<ver>-linux-aarch64.tar.gz` | ubuntu-24.04-arm, in Alpine, statically linked (musl) |
| `dolphin-tool-v<ver>-macos-arm64.tar.gz` | macos-15 |
| `dolphin-tool-v<ver>-macos-x86_64.tar.gz` | macos-15-intel |

Archives contain `bin/dolphin-tool` and Dolphin's `COPYING` (GPL-2.0-or-later). Each release lists
the upstream commit it was built from, and a `SHA256SUMS`.

## Releasing a new upstream version

[Renovate](renovate.json) tracks Dolphin's release tags in [`UPSTREAM`](UPSTREAM) (version and
commit) and opens a PR when there is a new one, which is your cue to release. It also keeps the
SHA-pinned GitHub Actions and the Alpine image up to date.

1. Merge Renovate's PR (or edit `UPSTREAM` yourself: `<tag> <commit sha>`).
2. Tag and push:
   ```sh
   git tag v2612 && git push origin main v2612
   ```
   [`release.yml`](.github/workflows/release.yml) builds every platform and creates the release.
   A suffixed tag (`v2612-rc1`) builds the same upstream version as a **prerelease**, for dry runs.
   Re-running the workflow (Actions → release → *Run workflow* with the tag) replaces the assets of
   an existing release.

## How it builds

[`build.sh`](build.sh) configures Dolphin with CMake, everything but `dolphin-tool` turned off and
its bundled libraries (`Externals/`) used, builds only the `dolphin-tool` target, smoke-tests it and
packs it. It runs the same locally, from a Dolphin checkout with its submodules:

```sh
git clone --recurse-submodules --branch 2612 https://github.com/dolphin-emu/dolphin
./build.sh dolphin 2612   # dist/dolphin-tool-v2612-<os>-<arch>.tar.gz
```

Windows isn't built: Dolphin's Windows build is a Visual Studio solution, and mise users there can
take Dolphin's own release, which ships `DolphinTool.exe`.
