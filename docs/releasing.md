# Publish a Helm chart release

GitHub Pages serves `index.yaml` and versioned chart archives. The chart's install name is `centralized-helm` and its source lives at the root of the repository.

1. Update the chart version in `Chart.yaml`, move the `Unreleased` entries in `CHANGELOG.md` under that version, and run the chart validation checks.
2. Merge the release commit to the default branch. Tag that commit as `chart-v<VERSION>`. For version `0.2.0`, use `chart-v0.2.0`.
3. Push the tag. The Publish Helm repository workflow packages every chart release tag and publishes the complete index to GitHub Pages. Keep published tags in place so users can pin earlier versions.
4. Verify with `helm repo update centralized` and `helm search repo centralized/centralized-helm --versions`.

The `chart-v0.1.0` tag remains available as `centralized/app`. To upgrade an existing release to the renamed chart, use the same release name, namespace, and values with `centralized/centralized-helm`.

The Pages workflow signs every tagged chart using the repository secret `HELM_SIGNING_PRIVATE_KEY`. It verifies each archive against [the release public key](../site/helm-signing-key.asc) before publishing. The published `.tgz.prov` files sit alongside their chart archives.

For initial setup, set the Pages publishing source to **GitHub Actions**. The deployment environment must allow release tag runs as well as manual runs on the default branch. The publish workflow always builds site assets from the default branch and packages chart archives from the tagged source.
