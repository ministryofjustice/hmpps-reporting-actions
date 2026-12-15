# Modernisation Platform GitHub OIDC

Backend workflows assume `github_actions_iam_role` in each DPR account via
GitHub Actions OIDC (`token.actions.githubusercontent.com`).

| Environment    | Account ID     |
|----------------|----------------|
| development    | `771283872747` |
| test           | `203591025782` |
| preproduction  | `972272129531` |
| production     | `004723187462` |

Role definition (applied per environment workspace), next to `circleci_iam_role`:

[`modernisation-platform/terraform/environments/digital-prison-reporting/iam.tf`](https://github.com/ministryofjustice/modernisation-platform/blob/main/terraform/environments/digital-prison-reporting/iam.tf)

Do **not** reuse `circleci_iam_role` trust. The GitHub Actions role attaches the
same `circleci_iam_policy` (permissions stay in sync). The OIDC provider is the
member-account GitHub provider created by MP bootstrap (`github-actions-plan`).

The composite action [`configure-aws-oidc`](../actions/configure-aws-oidc) maps
`environment` → account id and assumes
`arn:aws:iam::<account>:role/<role-name>` (default `github_actions_iam_role`).
