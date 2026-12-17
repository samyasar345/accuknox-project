# Windows Server 2025 / Active Directory setup

The Windows side of the lab: a domain controller that generates the security telemetry (logons, failed logons, process creation, group changes) forwarded to the Ubuntu host.

## 1. Domain controller
1. Fully update the server and give it a static IP. Confirm the Ubuntu host can ping it.
2. Server Manager → Add Roles and Features → **Active Directory Domain Services**.
3. Promote to a domain controller → **Add a new forest**, root domain `PTA.LOCAL` (lab domain, not a real PTA system).

## 2. Users, OUs and a restricted share
- In ADUC, create OUs under `PTA_STAFF` (Audit, Driver, Finance, Itadmin, Supervisor, Users) and a few test users.
- Create a folder shared only with the IT group (remove *Everyone*). Signing in as a non-privileged user and opening it produces access-denied events.

## 3. Audit policy
`secpol.msc` → Local Policies → Audit Policy, enable:
- Account logon events
- Logon events
- Object access
- Process tracking

Then run `gpupdate /force`. Raise the Security log max size (e.g. 512 MB) so long test runs don't roll over, and sync both machines to the same NTP source so timestamps line up.

## 4. Generate and check events
| Action | Event ID |
|---|---|
| Sign in / sign out | 4624 / 4634 |
| Wrong password | 4625 |
| Launch a program | 4688 |
| Add user to a privileged group | 4728 |

Check them in Event Viewer → Windows Logs → Security, then confirm they reach the cluster with `setup/verify.sh`.

## 5. Fluent Bit collector
Install Fluent Bit for Windows, copy [`fluent-bit/windows/fluent-bit.conf`](../fluent-bit/windows/fluent-bit.conf) into its `conf` folder, set `Host` to the Ubuntu host's IP, and run it as a service.
