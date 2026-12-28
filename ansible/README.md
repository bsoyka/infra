# Ansible

[Ansible](https://docs.ansible.com) configuration for my always-on machines. Terraform in the
other directories manages cloud and network services; this directory manages what's installed and
configured *on* the machines themselves: `groundstation`, the Raspberry Pi that runs Home
Assistant, and `irec-live`, the EC2 instance behind `irec.bensoyka.net`
([below](#irec-live)).

## Layout

| Path | Contents |
| --- | --- |
| `ansible.cfg` | Inventory and roles paths, `become` on by default |
| `requirements.yml` | Galaxy collections (`community.general`, `hifis.toolkit`, `amazon.aws`) |
| `site.yml` | Entry point; imports everything in `playbooks/` |
| `playbooks/servers.yml` | Applies the `common` role to the `servers` group |
| `playbooks/irec-live.yml` | Applies the `common` and `irec_live` roles to the `irec_live` group |
| `irec-live-state.yml` | One-off at cutover: copies IREC Live's state files up from the laptop (not part of `site.yml`) |
| `inventory/hosts.yml` | Hosts and groups (`servers`, `home_assistant`, `print_server`, `irec_live`) |
| `inventory/group_vars/`, `inventory/host_vars/` | Group and per-host settings |
| `roles/common/` | Timezone, base packages, and unattended upgrades (with read-only checks in `tasks/verify.yml`) |
| `roles/irec_live/` | Swap, the `irec` user, the checkout, secrets from Parameter Store, and the server and tunnel services (read-only checks in `tasks/verify.yml`) |
| `pyproject.toml`, `uv.lock` | Pinned Ansible version, managed with [uv](https://docs.astral.sh/uv) |

## What Ansible doesn't manage

- **The tailnet itself.** Tags, ACLs, and device settings live in [`../tailscale`](../tailscale).
  Hosts are reached by their MagicDNS names, so the control machine must be on the tailnet.
- **Home Assistant's configuration** (`~/ha-config` on `groundstation`). It's full of secrets and
  state that Home Assistant rewrites itself; its own backups cover it.

## Prerequisites

- [uv](https://docs.astral.sh/uv), then `uv sync` in this directory
- Galaxy collections: `uv run ansible-galaxy collection install -r requirements.yml`
- SSH access to `groundstation` as `bsoyka` over Tailscale, with the host key already in
  `known_hosts` (`irec-live` is [different](#irec-live))

## Usage

```sh
cd ansible
uv run ansible-playbook site.yml --check --diff
uv run ansible-playbook site.yml
```

There is no CI pipeline -- runs happen locally. `site.yml` covers both machines; add
`--limit groundstation` or `--limit irec-live` for one.

## Notes

- `roles/common` wraps `hifis.toolkit.unattended_upgrades` with `import_role` and passes it the
  `common_unattended_*` variables. Setting the update sources *replaces* the role's defaults, so
  Debian's security sources are listed explicitly alongside Raspberry Pi and Tailscale.
- Unattended upgrades never reboot `groundstation` on their own (`irec-live` does, at 4 a.m.:
  [below](#updates)). Package lists refresh around 02:30 and upgrades
  install around 03:00 (Central), clear of Home Assistant's nightly backup.
- The checks in `roles/common/tasks/verify.yml` are skipped in `--check` mode, since nothing has
  been written yet on a first run.

## irec-live

[IREC Live](https://github.com/bsoyka/irec-live) on a Debian 13 arm64 EC2 instance with no
inbound ports. A Cloudflare Tunnel ([`../irec`](../irec)) is the only way to the server, and
Cloudflare Access ([`../access`](../access)) only lets me in.

### How Ansible connects

The instance has no SSH and isn't on the tailnet, so Ansible uses the
[`amazon.aws.aws_ssm`](https://docs.ansible.com/projects/ansible/latest/collections/amazon/aws/aws_ssm_connection.html)
connection plugin (Session Manager). It needs:

- The [Session Manager plugin](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html)
  on this machine, and `boto3` (in `pyproject.toml`).
- AWS credentials that can start sessions on the instance and read and write the bucket below.
- An S3 bucket: every module is copied through it, not through the session. `bsoyka/irec-live`'s
  Terraform makes `bsoyka-irec-live-ansible`, private, with a one-day expiry. No secret goes
  through it: the machine fetches those from Parameter Store itself.
- The SSM agent on the instance (the same Terraform installs it at first boot).

The simpler alternative would be to put the instance on the tailnet (tagged `tag:server`) and
connect over Tailscale SSH like `groundstation`: no plugin and no bucket, but another agent and
a one-time auth key on the machine.

### What the machine holds

`irec-live-secrets` runs whenever either service starts, and copies everything under
`/irec-live/` in Parameter Store to where it's read: the Google token to the data directory, the
rest to `/run/irec-live/`, which doesn't survive a power-off. All are mode 0600. A name in
capitals becomes an environment variable for the server.

Besides the parameters in `bsoyka/irec-live`'s README, it needs `/irec-live/repo-deploy-key`: the
repo is private, so the machine checks it out with a read-only deploy key of its own.

The server and `cloudflared` are blocked from the instance metadata service, so neither can use
the machine's AWS role.

### First deploy

After `access/`, `bsoyka/irec-live`'s Terraform and secrets, and [`../irec`](../irec) (its README
has the order). Commands run from this directory unless they say otherwise.

1. Make the deploy key for the checkout, store the private half, give GitHub the public half
   (read-only is `gh`'s default), and delete both files. The key is made in a folder of its own
   outside every repository (this one is public), so no `git add` can pick it up:

```sh
mkdir -m 700 ~/irec-live-keys
```

```sh
ssh-keygen -t ed25519 -N '' -C irec-live-repo -f ~/irec-live-keys/repo-deploy-key
```

```sh
aws ssm put-parameter --profile admin --region us-east-1 --type SecureString --overwrite --name /irec-live/repo-deploy-key --value file://$HOME/irec-live-keys/repo-deploy-key
```

```sh
gh repo deploy-key add ~/irec-live-keys/repo-deploy-key.pub --repo bsoyka/irec-live --title irec-live
```

```sh
rm -r ~/irec-live-keys
```

2. In `inventory/host_vars/irec-live/vars.yml`, fill in `ansible_aws_ssm_instance_id` (the
   `instance_id` output of `bsoyka/irec-live`) and `irec_live_access_aud` (`irec_aud` from
   `access/`).

3. Make `inventory/host_vars/irec-live/local.yml` (gitignored) with the `ben_emails` output of
   `access/`:

```yaml
irec_live_access_emails:
  - you@example.com
```

4. Install what Ansible needs:

```sh
brew install --cask session-manager-plugin
```

```sh
uv sync
```

```sh
uv run ansible-galaxy collection install -r requirements.yml
```

5. Run the playbook (`--check` only works after a first real run):

```sh
env AWS_PROFILE=admin uv run ansible-playbook site.yml --limit irec-live
```

If Ansible on macOS dies with `A worker was found in a dead state`, add
`OBJC_DISABLE_INITIALIZE_FORK_SAFETY=YES` after `env`.

6. Once, at cutover, copy the laptop's state files up (ticks, pairings, presenters, short links).
   Stop the laptop's server first. This stops the server on the machine, copies each file the
   laptop has into the data directory as `irec`, and starts it again:

```sh
env AWS_PROFILE=admin uv run ansible-playbook irec-live-state.yml -e laptop=$HOME/personal/irec-live
```

Run it again to deploy a new version of the server. After changing a parameter, restart the
service that reads it (`irec-live`, or `cloudflared` for the tunnel token) from a shell on the
machine:

```sh
aws ssm start-session --profile admin --region us-east-1 --target INSTANCE_ID
```

### Updates

Everything that faces the internet is both updated and restarted without me:

- **Debian and `cloudflared`**: unattended upgrades, around 03:00 Central. When one needs a reboot
  (a new kernel), the machine reboots at 04:00 Central; the secrets fetch retries until Parameter
  Store answers, and both services start again on their own.
- **`cloudflared`** isn't restarted by its package, so `cloudflared-upgraded.path` watches the
  binary and restarts the tunnel when apt replaces it.
- **The SSM agent** (the only way in) isn't from an apt repository: a Systems Manager association
  in `bsoyka/irec-live`'s Terraform updates it every week.
- **The server** changes only when the playbook is run.
