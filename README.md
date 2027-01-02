# dependabot-fixes

Dependabot updates manifests and lock files but not the files generated from
them, such as a Nix `vendorHash` or a third-party licence list. These reusable
workflows regenerate them on its pull requests.

Pin the workflows to a commit of this repository.

## Any generated file

The `regenerate` workflow runs a just recipe in the dev shell and pushes what it
changed to the pull request.

It runs only on Dependabot pull requests from the same repository. A recipe that
changes nothing needs no commit. The job fails when the recipe fails, when it
changes a file that matches none of the `paths` patterns, or when it changes a
file and `REGENERATE_DEPLOY_KEY` is missing.

`.github/workflows/licenses.yml`:

```yaml
name: licenses

on:
  pull_request:
    paths:
      - "**/Cargo.toml"
      - Cargo.lock

permissions:
  contents: read

jobs:
  licenses:
    uses: stubbedev/dependabot-fixes/.github/workflows/regenerate.yml@<commit>
    with:
      recipe: licenses
      paths: THIRD-PARTY-LICENSES.md
      message: |
        licenses: THIRD-PARTY-LICENSES.md for the bumped crates (#${{ github.event.pull_request.number }})
    secrets:
      REGENERATE_DEPLOY_KEY: ${{ secrets.REGENERATE_DEPLOY_KEY }}
```

| Input | Purpose |
| --- | --- |
| `recipe` | The just recipe that regenerates the files |
| `paths` | Bash glob patterns, one per line, that every file the recipe changes must match; `*` also matches `/` |
| `message` | The message of the commit holding the regenerated files |
| `shell` | The dev shell the recipe runs in, `default` unless given |

| Secret | Required | Purpose |
| --- | --- | --- |
| `REGENERATE_DEPLOY_KEY` | Only when the recipe changes a file | Private key of a write deploy key; the push uses it so the new head gets a CI run |

### A repository's deploy key

Store the key as a Dependabot secret, so only Dependabot's runs can read it:

```sh
repo=stubbedev/<repository>
dir=$(mktemp -d)
ssh-keygen -q -t ed25519 -N '' -C 'regenerate workflow' -f "$dir/key"
gh repo deploy-key add "$dir/key.pub" -R "$repo" --allow-write --title 'regenerate workflow'
gh secret set REGENERATE_DEPLOY_KEY --app dependabot -R "$repo" < "$dir/key"
rm -rf "$dir"
```

The run that the key's push starts has no Dependabot actor and cannot read the
secret; the recipe changes nothing there and the job succeeds.

## The Nix vendorHash of a Go module

Dependabot updates `go.mod` and `go.sum` but not `vendorHash`, so every Nix build
of its pull request fails. The `vendor-hash` workflow is the `regenerate` workflow
with the `paths` pattern `*.nix` and a vendorHash commit message. It runs a just
recipe, `vendor-hash` unless the `recipe` input names another, and pushes the
result to the pull request.

It fails when the build fails for another reason, when the recipe changes a file
that is not a Nix file, or when the hash is stale and `VENDOR_HASH_DEPLOY_KEY` is
missing; the error then names `REGENERATE_DEPLOY_KEY`, the secret it is passed on
as.

### Setup

The recipe passes the file holding `vendorHash` and the flake attribute of the
vendor derivation:

```just
vendor-hash:
    nix run github:stubbedev/dependabot-fixes/<commit>#vendor-hash -- nix/package.nix .#default.goModules
```

The file must contain exactly one `vendorHash = "sha256-...";` line.

`.github/workflows/vendor-hash.yml`:

```yaml
name: vendor-hash

on:
  pull_request:
    paths:
      - go.mod
      - go.sum

permissions:
  contents: read

jobs:
  vendor-hash:
    uses: stubbedev/dependabot-fixes/.github/workflows/vendor-hash.yml@<commit>
    secrets:
      VENDOR_HASH_DEPLOY_KEY: ${{ secrets.VENDOR_HASH_DEPLOY_KEY }}
```

| Input | Default | Purpose |
| --- | --- | --- |
| `recipe` | `vendor-hash` | The just recipe that rewrites the Nix files holding `vendorHash` |
| `shell` | `default` | The dev shell the recipe runs in. It must not build a module whose `vendorHash` the recipe rewrites: a stale hash would keep the shell, and so the recipe, from starting |

| Secret | Required | Purpose |
| --- | --- | --- |
| `VENDOR_HASH_DEPLOY_KEY` | Only when a hash is stale | Private key of a write deploy key, set up as in [a repository's deploy key](#a-repositorys-deploy-key) under this secret name |
