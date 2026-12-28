# bsoyka/infra

This project contains [infrastructure-as-code](https://en.wikipedia.org/wiki/Infrastructure_as_code) (IaC) for my personal projects.
Not every piece of infrastructure I use is listed/controlled here, but I aim to [slowly migrate](https://github.com/users/bsoyka/projects/3) more configurations to this repository over time.

Cloud and network infrastructure is managed with [Terraform](https://developer.hashicorp.com/terraform), with state in S3.
The always-on machines themselves are configured with [Ansible](https://docs.ansible.com).
Terraform's version is pinned in `mise.toml`; Ansible's is pinned in `ansible/uv.lock`.

| Directory | Contents |
| --- | --- |
| [`dns/`](dns) | Cloudflare zones, DNS records, redirects, and zone settings |
| [`workers/`](workers) | Cloudflare Workers Custom Domains and KV namespaces |
| [`tailscale/`](tailscale) | Tailscale ACL policy, DNS, tailnet settings, and device configuration |
| [`share/`](share) | `share.bensoyka.com`: S3 + CloudFront for temporary screenshots and shared files |
| [`access/`](access) | Cloudflare Access for `bensoyka.net`, the domain for my own tools |
| [`bsp-portal/`](bsp-portal) | Deploy roles, permission boundaries, and the mail identity for [bsoyka/bsp-portal](https://github.com/bsoyka/bsp-portal) |
| [`contacts/`](contacts) | The TLS certificate for [bsoyka/contacts](https://github.com/bsoyka/contacts), my address book at `contacts.bensoyka.net` |
| [`irec/`](irec) | The Cloudflare Tunnel for [bsoyka/irec-live](https://github.com/bsoyka/irec-live) at `irec.bensoyka.net` |
| [`account/`](account) | Account-wide AWS settings: the CloudTrail trail and the billing alert |
| [`ansible/`](ansible) | Ansible for the always-on machines: the Home Assistant Pi (`groundstation`) and the IREC Live instance (`irec-live`) |
