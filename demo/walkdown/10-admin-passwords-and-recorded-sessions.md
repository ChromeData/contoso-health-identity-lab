# 10. Admin passwords and recorded sessions

Day 10 · 2 h (Bastion create takes about 11 minutes, delete about 9) · cost: Bastion Premium $0.45 an hour, about 1 hour; DC01 running

## Ticket (open it first)

- **Summary:** Ch10: secrets in Key Vault, no password in state, a recorded admin session through Bastion
- **Priority:** Medium
- **Request:** Show that admin secrets live in Key Vault and Terraform keeps no copy, then record one admin session to DC01 through Azure Bastion behind PIM, and delete Bastion the same hour.
- **Done when:** The state-leak run passes, one recording plays back, and Bastion no longer exists.

## Must already exist

Chapters 2 and 9. An owner-opened operator write session (`envs/operator`, `operator_write_session`) [PC, WSL]. DC01 started.

## Steps

1. [PC, WSL] [`lab/secrets/state-leak/README.md`](../../lab/secrets/state-leak/README.md), "Run it": `lab/secrets/state-leak/run.sh`. → The secret value is not in the state. **LIVE**
2. [PC] Azure portal > Key vaults > `kv-idlab-<suffix>` > Secrets. → Names only; you see no value without an activation. **LIVE**
3. [PC, WSL] `lab/scripts/operator/op bash lab/bastion/capture.sh owner-steps` (do what it prints), then `… capture.sh up`. Start a timer. → Bastion Premium created (about 11 minutes). **LIVE**
4. [PC] As `adm-presenter`: PIM > activate PIM-Demo-Readers, 1 hour, with a reason. Then Azure portal > `vm-dc01` > Connect > Bastion. → Before the activation: 403. After: the DC01 desktop. Run `whoami & hostname`. **LIVE**
5. [PC, WSL] `… capture.sh playback-on`. [PC] As the reviewer: Bastion > Settings > Session recordings > View recording. → The session plays. **LIVE**
6. [PC, WSL] `… capture.sh down`. → Bastion, its IP and the sandbox grants are gone (read back). Stop the timer. **LIVE**

## Say this (in your own words)

- I use Microsoft's own tools for PAM: Key Vault for secrets, Bastion Premium for recorded sessions only while capturing, Windows LAPS, Intune EPM and PIM. CyberArk and Conjur were removed. (ADR 0036)
- In the first run Bastion existed for about 58 minutes, about $0.45. (E133)
- The re-run worked under the read-only operator model: the operator writes only inside a session the owner opens, for at most 8 hours. (E186, ADR 0030)

## If it goes wrong

- DC01's Bastion page says no access for up to 25 minutes after the activation: Reader arrives through a group activation. Wait and reload. (`lab/bastion/README.md`)
- Playback says "Unable to get blob SAS URL": the reviewer needs the storage account key role. (`lab/bastion/README.md`)
- **Bastion still exists at the end of the day: delete it before you stop.** It bills by the hour.

## Undo

`capture.sh down`. Check Azure portal > Bastions: none.
