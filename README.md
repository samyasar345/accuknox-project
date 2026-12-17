# AccuKnox Runtime Security PoC: Kubernetes + Windows AD

> Our five-person team built a hybrid Windows AD + Kubernetes lab and used it to test AccuKnox/KubeArmor runtime enforcement for Western Australia's **Public Transport Authority (PTA)**. I owned the Linux and Kubernetes side, the agent onboarding, and the cross-platform log pipeline.
>
> **Stack:** Ubuntu 24.04 · MicroK8s · Helm · KubeArmor · AccuKnox (KSPM + runtime) · Fluent Bit · Windows Server 2025 / AD · Splunk

Postgraduate applied project (CSI6224, Master of Cyber Security, Edith Cowan University, Semester 2 2025), with PTA as the industry stakeholder and support from the AccuKnox team. Everything ran in a simulated, isolated lab. No PTA systems or data were used.

![AccuKnox KSPM dashboard for the lab cluster](docs/images/accuknox-dashboard.png)

## Key results

- **Runtime enforcement worked.** KubeArmor blocked reads under `/etc` (for example `/etc/shadow`) and blocked `curl` and `wget` inside the workload. Each attempt showed up as a violation in AccuKnox.
- **Windows telemetry reached the cluster.** AD events (4624, 4625, 4688, 4728) went from the DC through Fluent Bit and the Ubuntu host to the in-cluster receiver, and showed up in AccuKnox.
- **16-case test matrix, reviewed by PTA:** 5 passed, 3 partially passed and 8 could not be done. Almost all of the gaps were Windows-side controls that AccuKnox can't enforce. That was one of the project's main findings.
- **Verdict (as of late 2025):** AccuKnox was strong for Kubernetes runtime security but wasn't yet suitable as a single tool for a Windows-heavy estate like PTA's.

> [!NOTE]
> **These findings are a snapshot of AccuKnox from August to October 2025.** We tested a demo tenant with agent chart `v0.1.12`. At that point the platform had a fairly small feature set, several features were unavailable in the demo (such as AI policy recommendations), and we ran into the stability and documentation problems described below. AccuKnox has added many features since then, so some of these limitations may now be fixed. Treat the results as an evaluation of the product at that time, not of its current state. See [accuknox.com](https://www.accuknox.com/) for what it offers today.

## My role

I owned the Linux side end to end and connected the full pipeline:

- Built the Ubuntu 24.04 host and a single-node MicroK8s cluster ([`setup/01-microk8s.sh`](setup/01-microk8s.sh)).
- Deployed KubeArmor and wrote and tested the runtime policies ([`policies/`](policies/)).
- Built the two-stage Fluent Bit pipeline that carries Windows AD events into the cluster ([`fluent-bit/`](fluent-bit/), [`k8s/fb-receiver.yaml`](k8s/fb-receiver.yaml)).
- Registered the cluster in the AccuKnox portal, deployed the agents with Helm and debugged the agent pods ([`setup/04-accuknox-agents.sh`](setup/04-accuknox-agents.sh)).
- Handed the team a working pipeline that they used to run the test matrix.

## Architecture

```mermaid
flowchart LR
  subgraph WIN["Windows (PTA.LOCAL lab domain)"]
    C["Domain clients"] -->|"logons, file access"| DC["Windows Server 2025<br/>AD DS + audit policy"]
    DC --> FBW["Fluent Bit<br/>winlog input"]
  end
  subgraph UBU["Ubuntu 24.04 host"]
    FBU["Fluent Bit receiver<br/>:24224"]
    subgraph K8S["MicroK8s"]
      FBR["fb-receiver pod"]
      KA["KubeArmor<br/>(LSM enforcement)"]
      AG["AccuKnox agents"]
      WL["lab/ubuntu workload"]
    end
  end
  FBW -->|"forward / TCP 24224"| FBU --> FBR
  KA -->|"blocks file + process actions"| WL
  KA -->|"violations"| AG
  FBR --> AG
  AG -->|"posture + runtime alerts"| SAAS["AccuKnox SaaS dashboard"]
  DC -.->|"separate path"| SPL["Splunk"]
```

Windows machines only ever talk to the Ubuntu collector, never to the SaaS endpoint. That keeps the domain controller's outbound traffic to a minimum. Splunk ran alongside as a second way to analyse Windows events, because AccuKnox's handling of Windows telemetry was limited. The original design diagrams are in [`docs/images/`](docs/images/).

## Runtime policies

| Policy | File | Test | Result |
|---|---|---|---|
| Deny file reads under `/etc` (recursive) | [`ksp-deny-etc-recursive.yaml`](policies/ksp-deny-etc-recursive.yaml) | `cat /etc/shadow` in the pod | ✅ Blocked, alert under *Runtime → File Violations* |
| Block `curl` / `wget` execution | [`ksp-deny-curl-wget.yaml`](policies/ksp-deny-curl-wget.yaml) | `curl google.com` in the pod | ✅ Blocked, alert under *Runtime → Process Violations* |
| Windows AD log visibility | [`fluent-bit/`](fluent-bit/) | Failed logon, group change on the DC | ✅ Events 4625 and 4728 received in the cluster (visibility only; AccuKnox can't enforce on Windows) |

```yaml
# policies/ksp-deny-curl-wget.yaml (excerpt)
spec:
  selector:
    matchLabels: { app: ubuntu }
  process:
    matchPaths:
      - path: /usr/bin/curl
      - path: /usr/bin/wget
  action: Block
```

## Test matrix results

We wrote a 16-case *Runtime Security and Micro-Segmentation Test Matrix* and had PTA review it before any testing began. The full matrix, with steps, expected events and outcomes, is in [`docs/test-matrix.xlsx`](docs/test-matrix.xlsx).

| ID | Area | Outcome |
|---|---|---|
| W1 | Baseline user/group tiering | ✅ Passed |
| W2 | Domain password policy | ✅ Passed |
| W3 | Fine-grained passwords for admins | ❌ AccuKnox can't enforce password policy |
| W4 | MFA for admin logon | ❌ Not possible in this lab |
| W5 | Group escalation detection | ❌ AccuKnox can't control Windows configuration |
| W6 | Block password spray from K8s | ❌ Not possible in this lab (may work on cloud clusters) |
| W7 | Block token theft / DNS exfiltration from pods | ❌ Not possible in this lab |
| W8 | Sensitive SMB share auditing | ⚠️ Partial: audited through Splunk, not AccuKnox |
| W9 | Kerberos failure monitoring | ❌ Not possible in this lab |
| W10 | GPO / audit policy tampering | ❌ AccuKnox can't control Windows configuration |
| W11 | Privileged logon monitoring (4672) | ✅ Passed |
| W12 | LAPS local admin rotation | ❌ Not possible in this lab |
| W13 | Read-only K8s dashboard user (RBAC) | ✅ Passed |
| W14 | Positive control (remove policy, retest) | ⚠️ Partial: Linux side only |
| W15 | Resilience after host reboot | ✅ Passed: all agents and protections recovered |
| W16 | Two-sided evidence bundle | ⚠️ Partial: Linux monitored, Windows logs forwarded |

<table>
<tr>
<td><img src="docs/images/accuknox-agent-pods.png" alt="AccuKnox and KubeArmor pods running"><br><sub>AccuKnox and KubeArmor agents running in the cluster</sub></td>
<td><img src="docs/images/windows-events-in-cluster.png" alt="Windows security events received in the cluster"><br><sub>Windows Security events (4624/4634) received on the Linux side</sub></td>
</tr>
</table>

## What I learned

- **Know the scope of the tool before you design tests around it.** AccuKnox is Linux- and Kubernetes-first. Half the matrix targeted Windows controls it can't enforce. Checking platform support first would have put that effort into K8s network policy and exfiltration tests.
- **Keep the infrastructure simple.** Our early tries on Azure VMs and Docker ran into NAT and namespace conflicts that broke log forwarding. Moving to a single host with static IPs made everything reproducible.
- **Vendor maturity counts as much as features.** We hit `CrashLoopBackOff` in the `agents-operator` and `knoxguard-controller` pods with little diagnostic output. The docs left out supporting components, and the vendor prefers to do installs itself. All of this went into our recommendation.
- **Ask how the "AI" works.** The vendor couldn't explain how its AI policy features handle data. For a public-sector buyer, that's a compliance problem in itself.

- **Security tools change quickly, so date your evaluation.** AccuKnox has grown a lot since we tested it. An evaluation is only useful if it says which version and time period it covers. That's why this repo records both.

### Recommendations from the report (2025)
1. Use AccuKnox only for the Kubernetes estate, alongside existing Windows tooling (Splunk or Microsoft Sentinel).
2. Test on a multi-node cluster before deciding to adopt it.
3. Require self-service onboarding, version-controlled docs and an AI governance statement from the vendor.

## Reproduce it

```bash
./setup/01-microk8s.sh            # Ubuntu host + MicroK8s
./setup/02-fluent-bit-receiver.sh # receiver for Windows events
./setup/03-kubearmor.sh           # runtime enforcement
ACCUKNOX_JOIN_TOKEN=... ACCUKNOX_TENANT_ID=... ./setup/04-accuknox-agents.sh
./setup/05-apply-policies.sh      # deploy workload, apply + trigger policies
./setup/verify.sh                 # end-to-end checks
```

The Windows side is covered in [`setup/windows-ad.md`](setup/windows-ad.md). You need an AccuKnox tenant to generate a join token. Don't commit the token.

## Repository layout

```
policies/      KubeArmor policies (file + process enforcement)
k8s/           Test workload and in-cluster Fluent Bit receiver
fluent-bit/    Windows collector and Ubuntu receiver configs
setup/         Install scripts, verification, Windows AD runbook
docs/          Team deliverables: final report (PDF), presentation, test matrix, screenshots
```

## Team

The report, presentation, test matrix and screenshots in `docs/` were produced by the whole team:


Himel Banik, Md Samin Yasar, Moinul Hasan, Thilina Sanka Marasinghe, Arijit Chakma.
Academic supervisor: Dr Ahmed Ibrahim (ECU). Course coordinator: Dr Jumana Abu-Khalaf. Industry supervisor: Dr Junaid Chaudhury (PTA).

## License

The code and configuration in `policies/`, `k8s/`, `fluent-bit/` and `setup/` are released under the [MIT License](LICENSE). Everything in `docs/` (the report, presentation, test matrix and screenshots) is the joint work of the project team listed above, all rights reserved.
