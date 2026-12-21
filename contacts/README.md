# contacts foundation

The one part of [bsoyka/contacts](https://github.com/bsoyka/contacts) (my address book at
`contacts.bensoyka.net`) that has to live here: its TLS certificate, because validating it means
writing a DNS record in a zone this repo manages.

Everything else about the app (bucket, table, function, API) is Terraform in that repo.

## What is here

| File | Contents |
| --- | --- |
| `certs.tf` | The ACM certificate for `contacts.bensoyka.net`, validated through DNS |
| `locals.tf` | The hostname and the `bensoyka.net` zone ID |
| `outputs.tf` | The certificate ARN that `bsoyka/contacts` attaches |

Related pieces in other modules:

- [`access/`](../access): the Cloudflare Access application for the hostname, and its audience
  tag (`contacts_aud`).
- [`dns/`](../dns): the proxied record pointing the hostname at the app's API Gateway domain.

## Prerequisites

Same as [`share/`](../share) for AWS and [`dns/`](../dns) for Cloudflare (the token only needs
Zone, DNS, Edit on `bensoyka.net` for this module).

## Order of a first deploy

1. Apply this module, then `terraform output certificate_arn`.
2. Apply [`access/`](../access), then `terraform output contacts_aud` and
   `terraform output ben_emails`.
3. In `bsoyka/contacts`, put those in `terraform/terraform.tfvars` and apply. Note its
   `dns_target` output.
4. Set `contacts_api_target` in [`dns/zones-bensoyka-net.tf`](../dns/zones-bensoyka-net.tf) to
   that value and apply `dns/`.

```sh
cd contacts
terraform init
terraform apply
terraform output
```
