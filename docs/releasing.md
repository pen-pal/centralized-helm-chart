# Publish a Helm chart release

Releases are automated with [Release Please](https://github.com/googleapis/release-please). The chart's install name is `centralized-helm` and its source lives at the root of the repository.

## How a release happens

1. Merge pull requests to `main` with [Conventional Commit](https://www.conventionalcommits.org/) titles. `fix:` makes a patch release, `feat:` a minor release, and `feat!:` or a `BREAKING CHANGE:` footer a major release. `docs:`, `ci:`, `chore:` and `test:` don't release anything.
2. The [release-please workflow](../.github/workflows/release-please.yaml) keeps one `chore: release chart X.Y.Z` pull request open. It bumps `version` in `Chart.yaml`, updates `.release-please-manifest.json` and writes the `CHANGELOG.md` section.
3. Review that pull request. For a breaking release, add upgrade notes to `docs/configuration.md` in the same pull request.
4. Merge it. Release Please tags the merge commit `chart-vX.Y.Z` and creates the GitHub release. The workflow then:
   - signs every tagged chart with `HELM_SIGNING_KEY`, verifies it against [the release public key](../site/helm-signing-key.asc), and publishes the Helm repository to GitHub Pages
   - pushes the chart to `oci://ghcr.io/penpalabs/charts/centralized-helm` and signs it with keyless cosign
   - appends contributor credits to the release notes
5. Verify with `helm repo update centralized` and `helm search repo centralized/centralized-helm --versions`.

Keep published tags in place so users can pin earlier versions. The Pages build packages every `chart-v*` tag.

## One-time setup

- **Pages:** set the Pages publishing source to **GitHub Actions**. The `github-pages` environment must allow deployments from `main`.
- **Signing key:** store the ASCII-armored GPG private key, without a passphrase, as the repository secret `HELM_SIGNING_KEY`. The current key's fingerprint is `C9FAB3405D477EFE041282ADE9BC178CC69C17E6`.
- **Release Please permissions:** enable **Settings → Actions → General → Allow GitHub Actions to create and approve pull requests**.
- **Release App (recommended):** GitHub doesn't run CI on pull requests opened with `GITHUB_TOKEN`. To get checks on the release PR, create a GitHub App with contents, pull requests and issues write access, install it on the repository, and set the variable `RELEASE_APP_CLIENT_ID` and the secret `RELEASE_APP_PRIVATE_KEY`.
- **GHCR package:** after the first OCI push, open the `charts/centralized-helm` package settings and set its visibility to **Public**.

## Rotate the signing key

The publish workflow refuses to sign unless three things agree: the `HELM_SIGNING_KEY` secret, `site/helm-signing-key.asc`, and the `HELM_SIGNING_KEY_FINGERPRINT` value in [publish-pages.yaml](../.github/workflows/publish-pages.yaml). To rotate:

1. Generate a new signing-only key, and keep an encrypted offline backup and its revocation certificate.
2. Update the `HELM_SIGNING_KEY` secret.
3. In one pull request, replace `site/helm-signing-key.asc` with the new public key, and update `HELM_SIGNING_KEY_FINGERPRINT`, the fingerprint in the README and the one above.
4. Merge it. The Pages workflow runs because the key file changed, and it re-signs every published version with the new key.

## Manual runs

- Rebuild the Pages repository: run **Publish Helm repository** from the Actions tab.
- Publish an existing tag to GHCR, such as a release made before OCI publishing existed: run **Publish OCI chart** with the tag, for example `chart-v1.0.0`.

## History

The `chart-v0.1.0` tag remains available as `centralized/app`. To upgrade an existing release to the renamed chart, use the same release name, namespace and values with `centralized/centralized-helm`.
