# irec foundation

The Cloudflare Tunnel for [bsoyka/irec-live](https://github.com/bsoyka/irec-live) (my tool for
running IREC meetings, at `irec.bensoyka.net`). The instance has no inbound ports: `cloudflared`
on it connects out to this tunnel.

The instance, its role, and the parameters it reads are Terraform in `bsoyka/irec-live`.

## What is here

| File | Contents |
| --- | --- |
| `tunnel.tf` | The `irec-live` tunnel and its one route, to `http://127.0.0.1:8027` (anything else is a 404) |
| `locals.tf` | Account ID, hostname, tunnel name, origin |
| `outputs.tf` | The tunnel ID |

Related pieces in other modules:

- [`access/`](../access): the Cloudflare Access application for the hostname, and its audience
  tag (`irec_aud`).
- [`dns/`](../dns): the proxied record pointing the hostname at the tunnel.
- [`ansible/`](../ansible): what runs on the instance (`irec_live` role).

## Prerequisites

Same as [`share/`](../share) for AWS (state, and writing one parameter) and [`dns/`](../dns) for
Cloudflare. `CLOUDFLARE_API_TOKEN` additionally needs, at the account level:

- Cloudflare Tunnel → Edit

The token command below also needs `curl` and `jq`.

## Order of a first deploy

Access goes first, so the hostname is never reachable without its application. (The catch-all
already covers it; this one adds the stricter cookie and the audience tag the server checks.)

1. Apply [`access/`](../access) and note the audience tag:

```sh
cd access
```

```sh
terraform init
```

```sh
terraform apply
```

```sh
terraform output irec_aud
```

2. Apply `bsoyka/irec-live`'s `terraform/` (its README), note `instance_id`, and put its secrets
   in Parameter Store.

3. Apply this module:

```sh
cd ../irec
```

```sh
terraform init
```

```sh
terraform apply
```

4. Send the tunnel's token to Parameter Store, from this directory. It passes through pipes only:
   never the state, the shell history, or the screen.

```sh
printf 'header = "Authorization: Bearer %s"\n' "$CLOUDFLARE_API_TOKEN" | curl -fsS -K - "https://api.cloudflare.com/client/v4/accounts/c13c82492d318fee88e1d77400282706/cfd_tunnel/$(terraform output -raw tunnel_id)/token" | jq -ejr .result | aws ssm put-parameter --profile admin --region us-east-1 --type SecureString --overwrite --name /irec-live/tunnel-token --value file:///dev/stdin
```

5. Configure the machine: [`ansible/README.md`](../ansible/README.md#irec-live).

6. Set `irec_tunnel_id` in [`dns/zones-bensoyka-net.tf`](../dns/zones-bensoyka-net.tf) to the
   value of `terraform output -raw tunnel_id`, then apply `dns/`:

```sh
cd ../dns
```

```sh
terraform apply
```
