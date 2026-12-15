# hmpps-reporting-actions

Composite GitHub Actions for HMPPS Digital Prison Reporting.

This repo holds **step-level building blocks**. Full job pipelines live in
[`hmpps-reporting-workflows`](https://github.com/ministryofjustice/hmpps-reporting-workflows).

**Apps call workflows, not these actions.** Only workflows pin action SHAs
(MoJ org policy). See [`docs/versioning.md`](docs/versioning.md).

## Layout

```text
actions/<name>/action.yml   # public composite actions
docs/versioning.md          # tag / pin convention
```

## Versioning

Consuming workflows pin a **full commit SHA** (not `@v1` / `@main`):

```yaml
uses: ministryofjustice/hmpps-reporting-actions/actions/setup-node-npm@2f0798b99b99d4b1fda8540e7dbce0ad0e9d890f # v1.0.2
```

Pushing to `main` auto-creates the next patch tags via
[`.github/workflows/release.yml`](.github/workflows/release.yml)
(`v1.0.0` + moving `v1` / `v1.0`). Use **workflow_dispatch** for minor/major.

Until a release tags the Modernisation Platform actions, workflows may temporarily
pin `@main` — see `hmpps-reporting-workflows/BACKEND_ACTIONS_PIN.md`.

## Actions

### Cloud Platform

| Action | Purpose |
|--------|---------|
| [`setup-node-npm`](actions/setup-node-npm) | Setup Node + npm install (`npm run setup` by default) |
| [`bump-version`](actions/bump-version) | Apply version bump, commit, tag, open PR |
| [`update-sentry-release-secret`](actions/update-sentry-release-secret) | Patch a k8s secret key (default `RELEASE_GIT_SHA`) with the deployed git SHA |
| [`prepare-ip-allowlist`](actions/prepare-ip-allowlist) | Write HMPPS IP allowlist groups file + emit Helm args |

Used from Cloud Platform workflows (`node_validate`, `pr_checks`, `deploy_env`)
and from app stubs (`bump-version.yml`).

### Modernisation Platform

| Action | Purpose | Key inputs |
|--------|---------|------------|
| [`configure-aws-oidc`](actions/configure-aws-oidc) | Assume `github_actions_iam_role` in the target MP account via GitHub OIDC | `environment`, `role-name`, `region` |
| [`publish-s3-artifacts`](actions/publish-s3-artifacts) | Publish jars / zips / files to `dpr-artifact-store` or `dpr-glue-jobs` (`main` vs `dev-sandbox`) | `mode` (`gradle` \| `python` \| `files`), `app`, `version`, `dry-run` |
| [`update-lambda-code`](actions/update-lambda-code) | Point a Lambda at the versioned S3 object (dry-run then real) | `function-name`, `artifact-kind`, `refresh` |
| [`semtag-version`](actions/semtag-version) | Preview or push the next patch tag (`nico2sh/semtag`) | `mode` (`preview` \| `tag`) |

Which workflow calls which action:

```mermaid
flowchart LR
  subgraph workflowsRepo [hmpps-reporting-workflows]
    g[backend_gradle_pipeline]
    p[backend_python_pipeline]
    s[backend_s3_sync]
    t[backend_terraform]
    r[backend_release_pipeline]
    f[frontend pipelines]
  end

  subgraph actionsRepo [hmpps-reporting-actions]
    oidc[configure-aws-oidc]
    pub[publish-s3-artifacts]
    lam[update-lambda-code]
    sem[semtag-version]
    node[setup-node-npm]
    sentry[update-sentry-release-secret]
    ip[prepare-ip-allowlist]
  end

  g --> sem
  g --> oidc
  g --> pub
  g --> lam
  p --> sem
  p --> oidc
  p --> pub
  p --> lam
  s --> oidc
  s --> pub
  t --> oidc
  r --> oidc
  r --> pub
  r --> lam
  f --> node
  f --> sentry
  f --> ip
```

Full pipeline docs:
[`hmpps-reporting-workflows` README](https://github.com/ministryofjustice/hmpps-reporting-workflows).

### `update-sentry-release-secret`

Assumes kubectl is already authenticated (e.g. by `deploy_env`). Does not create
the secret — Cloud Platform Terraform does not manage Sentry secrets; the secret
must already exist in the target namespace.

```yaml
- uses: ministryofjustice/hmpps-reporting-actions/actions/update-sentry-release-secret@v1
  with:
    secret-name: hmpps-digital-prison-reporting-mi-ui-sentry
    release-sha: ${{ steps.sentry-sha.outputs.sha }}
    namespace: ${{ secrets.KUBE_NAMESPACE }}
```

## Related

- Orchestrators: `ministryofjustice/hmpps-reporting-workflows`
- Releases board: `ministryofjustice/hmpps-reporting-releases`
- CircleCI parity (Cloud Platform): `ministryofjustice/hmpps-circleci-orb`
- CircleCI parity (Modernisation Platform): `ministryofjustice/hmpps-reporting-orb`
