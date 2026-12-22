# bsp-portal foundation

The parts of [bsoyka/bsp-portal](https://github.com/bsoyka/bsp-portal) (the client portal and Studio
for Ben Soyka Photography) that its own deploys must not be able to change: how GitHub Actions
signs in to AWS, what a deploy may do, the ceiling on what its functions may do, and the mail
identity it sends from.

Everything else about the portal is Terraform in that repo, applied by its deploys.

## What is here

| File | Contents |
| --- | --- |
| `oidc.tf` | One deploy role per environment: staging trusts GitHub Actions, production only my own sign-in |
| `deploy-policy.tf` | What a deploy may and may never do, and each deploy role's permissions boundary |
| `function-boundary.tf` | The permissions boundary every function role must carry |
| `ses.tf` | The `mail.soyka.photos` SES identity, its MAIL FROM host, and its DKIM records |
| `certs.tf` | TLS certificates for the four hostnames, validated through DNS |
| `cloudfront.tf` | One origin access control per environment |
| `locals.tf` | Environments, their name prefixes and paths, and the staging recipient allowlist |
| `outputs.tf` | Role and boundary ARNs, and the naming rules `bsp-portal` has to follow |

Related pieces in other modules:

- [`dns/`](../dns): the MX and SPF for `bounce.mail.soyka.photos`, DMARC for `mail.soyka.photos`,
  and the `soyka.photos` zone settings (TLS 1.2 minimum, strict SSL, HSTS).
- [`access/`](../access): the Cloudflare Access applications for Studio and its MCP server.

## The rules a deploy lives under

| | Staging | Production |
| --- | --- | --- |
| Assumed from | GitHub Actions, in the GitHub environment `staging` | My own IAM Identity Center session, never GitHub |
| Resource names start with | `bsp-staging-` | `bsp-prod-` |
| Tags (where ARNs have no name) | `Project = bsp-portal`, `Environment = staging` | `Project = bsp-portal`, `Environment = production` |
| IAM path for function roles | `/bsp-portal/staging/` | `/bsp-portal/production/` |
| Parameter Store | `/bsp-portal/staging/` | `/bsp-portal/production/` |
| Terraform state | `bsoyka-tfstate/bsp-portal/staging/` | `bsoyka-tfstate/bsp-portal/production/` |

- A deploy can create function roles only under its IAM path and only with the function boundary
  attached, so code from a pull request cannot give itself more than the boundary allows.
- A deploy cannot read or write `secrets/` under its Parameter Store path, or anything under the
  other environment's path. Runtime secrets (Stripe keys, the webhook secret, the Claude API key)
  are put there by hand as SecureStrings. Functions read them at run time.
- Staging functions can send mail only to the SES mailbox simulator and my own domains. SES's
  sandbox is per account, so it cannot keep staging away from real clients; this does.
- A deploy cannot create or change CloudFront origin access controls or cache, origin request, or
  response headers policies, because their ARNs carry neither names nor tags. It uses the origin
  access control from `cloudfront.tf` and AWS's managed policies, and sets response headers in a
  CloudFront Function named with its prefix.
- A deploy cannot act on a distribution or API that carries another project's `Project` tag or
  the other environment's `Environment` tag. An **untagged** distribution or API elsewhere in the
  account is the one gap: a deploy could tag it as its own. Keep every one of them tagged.
- If a deploy is refused for something legitimate, add the action in a pull request here. Do not
  widen a resource to `*`.

## Prerequisites

Same as [`share/`](../share) for AWS and [`dns/`](../dns) for Cloudflare (the token only needs
Zone, DNS, Edit on `soyka.photos` and `bensoyka.net` for this module).

## First deploy

```sh
cd bsp-portal
terraform init
terraform apply
terraform output
```

The GitHub OIDC provider already exists in the account and is only looked up, so check that its
audiences include `sts.amazonaws.com` (IAM → Identity providers).

Then, by hand:

1. In `bsoyka/bsp-portal`, create the GitHub environment `staging` and set its variable
   `AWS_DEPLOY_ROLE_ARN` from `deploy_role_arns`. There is no `production` environment: GitHub
   only offers required reviewers on private repos to Enterprise accounts, so production is
   deployed by hand (below).
2. Apply [`dns/`](../dns) so the bounce host's MX and SPF and the subdomain's DMARC exist, then
   check in the SES console that `mail.soyka.photos` shows as verified with a custom MAIL FROM.
3. Once Cloudflare DMARC Management has issued a reporting address for `soyka.photos`, add it as
   `rua` on `_dmarc.mail.soyka.photos` in `dns/email-auth.tf`.

## Deploying production

Production is deployed from my machine, with the production role, so it runs under the same limits
as a staging deploy:

```sh
aws sso login
aws sts assume-role \
  --role-arn "$(terraform output -json deploy_role_arns | jq -r .production)" \
  --role-session-name production-deploy
```

Export the credentials it returns (or add a profile with `role_arn` and `source_profile` to
`~/.aws/config`), then run the production deploy from a checkout of `bsoyka/bsp-portal` at the
commit that was tested on staging.

## Not here

- The hostnames' own DNS records. They point at CloudFront distributions that the first
  `bsp-portal` deploy creates, so they are added to [`dns/`](../dns) after it: fill in
  `local.bsp_portal_targets` (`zones-soyka-photos.tf`) and `local.bsp_studio_targets`
  (`zones-bensoyka-net.tf`) from that deploy's `dns_records` output. The Studio hosts are
  proxied (orange cloud) for Access to apply; the portal hosts are DNS-only.
- CloudTrail and the billing alarm the portal's spec asks for are account-wide and are not part
  of this module yet.
- Service tokens for Studio's MCP server are made by hand, like every other service token (see
  [`access/`](../access)).
