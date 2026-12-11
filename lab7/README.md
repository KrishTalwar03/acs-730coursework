# ACS730 Lab 7 — Kubernetes and verified deployment

## Pinned tools and bootstrap

The course installer pins **kubectl v1.31.1**, **kind v0.24.0**, and **kubeconform v0.8.0**. The kind node is Kubernetes v1.31.0, pinned by digest in `kind-cluster.yaml`. These are the intended versions; capture the actual workstation versions when running.

1. From CloudShell or the AWS Console, verify the lab workstation's ID, region and that no work will be interrupted. Stop it, change its type to `t3.large`, start it, wait for status checks, and reconnect using the new public IP. Do not do this from the workstation's own shell.
2. On the workstation, from the repo root, run `./scripts/install-lab-tools.sh lab4` (Docker) and `./scripts/install-lab-tools.sh lab7`. Start a new login session if just added to the Docker group.
3. Run `lab7/scripts/create-cluster.sh`. This builds the Lab 4 Dockerfile unchanged, loads the image into the kind node's containerd, creates the Namespace first, and applies the Kubernetes objects. If the image isn't loaded, the node cannot use the host Docker copy. The intentionally non-sensitive demo Secret is public; never put real credentials here.

## Week 9: verify and debug

Use `kubectl --context kind-acs730-lab7` for the commands below if it isn't the current context. Run `lab7/scripts/collect-evidence.sh week9` to capture real evidence, or use the commands below.

```bash
kubectl get nodes
kubectl -n lab7 get deploy,pods,svc
curl -fsS http://127.0.0.1:8080/healthz
kubectl -n lab7 scale deployment/lab4-app --replicas=3
kubectl -n lab7 rollout status deployment/lab4-app --timeout=120s
kubectl -n lab7 get pods -l app.kubernetes.io/name=lab4-app
pod=$(kubectl -n lab7 get pods -l app.kubernetes.io/name=lab4-app -o jsonpath='{.items[0].metadata.name}')
kubectl -n lab7 delete pod "$pod"
kubectl -n lab7 rollout status deployment/lab4-app --timeout=120s
kubectl -n lab7 get pods -l app.kubernetes.io/name=lab4-app
kubectl -n lab7 scale deployment/lab4-app --replicas=2
kubectl -n lab7 rollout status deployment/lab4-app --timeout=120s
```

To reproduce a readiness failure before the runner exercise, temporarily change only the readiness path:

```bash
kubectl -n lab7 patch deployment lab4-app --type=strategic -p '{"spec":{"template":{"spec":{"containers":[{"name":"app","readinessProbe":{"httpGet":{"path":"/not-a-health-endpoint","port":"http"}}}]}}}}'
kubectl -n lab7 rollout status deployment/lab4-app --timeout=30s  # expected failure; continue separately
kubectl -n lab7 get pods -l app.kubernetes.io/name=lab4-app
# Choose the non-Ready pod from the output above:
kubectl -n lab7 describe pod <pod>
kubectl -n lab7 logs <pod> -c app
kubectl -n lab7 rollout undo deployment/lab4-app
kubectl -n lab7 rollout status deployment/lab4-app --timeout=120s
```

The Deployment selector matches the Pod template label, so the Deployment manages the correct Pods. The Service matches the same label to select ready backends. A wrong Service selector can leave healthy Pods but no Service endpoints; a Deployment selector inconsistent with its template is rejected. Readiness controls whether a Pod receives traffic; liveness can restart the container. Requests affect scheduling; limits bound container use.

## Week 10: runner and deployment identity

Register an **individual repository runner** on the disposable lab workstation via Settings → Actions → Runners. Use a dedicated non-root OS account and the custom `lab7` label; install and start the runner as a systemd service under that account. Use the exact download and registration commands GitHub shows for the OS/architecture. Only the owner handles the registration token; never place it in a command transcript or the repo. The runner needs local Docker access to build and load images. Do not place any AWS user keys, SSH keys or admin kubeconfigs in the runner's account. Do not expose the Docker daemon on the network.

Using the admin context, run `sudo -v`, then `lab7/scripts/create-deployer-config.sh <runner-linux-user>`. It installs a short-lived ServiceAccount kubeconfig at `/etc/lab7/deployer.kubeconfig`. Refresh it when needed, then remove it at cleanup. Treat it as a credential even though its Role is scoped.

Set `KUBECONFIG=/etc/lab7/deployer.kubeconfig` for the following checks, running as the service account's Linux user (e.g., `sudo -u <runner-linux-user> env KUBECONFIG=/etc/lab7/deployer.kubeconfig kubectl ...`). `lab7/scripts/collect-evidence.sh auth <runner-linux-user>` records the checks. Capture **yes** on patching this Deployment and **no** on other Deployments, Secrets, and cross-namespace operations; record actual output.

```bash
kubectl -n lab7 auth can-i patch deployments.apps/lab4-app
kubectl -n lab7 auth can-i watch deployments.apps/lab4-app
kubectl -n lab7 auth can-i patch deployments.apps/other-app
kubectl -n lab7 auth can-i get secrets
kubectl -n default auth can-i patch deployments.apps/lab4-app
```

The PR validation uses a GitHub-hosted runner. The deployment job runs only on `main` using the self-hosted `lab7` runner: push is the only automatic trigger; the manual dispatch on `main` is for the lab exercise. The kind API listens on the workstation's loopback address and is not reachable from a separate GitHub-hosted VM; giving that VM Kubernetes permissions doesn't change network reachability. The deploy builds the existing Lab 4 image tagged with the commit SHA, loads it into kind, then updates the Deployment using the scoped identity. `rollout status --timeout=120s` makes a non-Ready deployment fail the job. The deploy doesn't reapply the bootstrap manifest afterward, which would reset the image.

Capture the successful run first. Use **Run workflow** on **main** with the failure exercise checked to choose a unique tag that is deliberately not loaded. Verify the update succeeded and the rollout step turned red (not an unrelated runner/auth failure). Using the admin context on the workstation, capture rollback with `lab7/scripts/collect-evidence.sh undo`, or run the commands below:

```bash
kubectl --context kind-acs730-lab7 -n lab7 rollout undo deployment/lab4-app
kubectl --context kind-acs730-lab7 -n lab7 rollout status deployment/lab4-app --timeout=120s
curl -fsS http://127.0.0.1:8080/healthz
```

Rollout undo restores an earlier Pod template in the cluster, not a commit or workflow in Git. If the source had caused the failure instead of this exercise input, revert or fix the source and submit it through a PR.

### Public-repository runner risk

Fork PR jobs belong on GitHub-hosted workers only. Restrict changes reaching `main` to trusted review, guard deploy jobs to `main`, use a repo-specific runner label, pin the checkout action, disable persisted checkout credentials, keep the token short-lived, and use a one-Deployment namespaced Role. Keep the API and NodePort mapping on loopback and do not open their ports in the EC2 security group. **Residual risk:** code approved into `main`, a compromised maintainer account, or a compromised image/dependency can still execute on the persistent runner. Docker-group access is effectively root on this host and can bypass Kubernetes RBAC or reach an attached instance profile. The ServiceAccount Role limits the API credential only, not the workstation or cloud permissions. Use a dedicated disposable host, remove unnecessary cloud permissions where the lab allows, and stop and deregister the runner promptly.

### Budget and teardown

EKS is a cost decision, not an IAM blocker: the lab specifies that `eks:CreateCluster` is permitted. Standard-support EKS is **USD $0.10/cluster-hour**, or **$73 for 730 hours**, before worker nodes, storage or public IP. That control-plane fee alone exceeds the **$50** lab budget. In US East (N. Virginia), the Linux `t3.large` example is **$0.0832/hour**, about **$2/day** or **$60.74 for 730 hours** continuously, before extras. kind adds no managed control-plane fee; only run the workstation for lab sessions to stay within budget. Sources: [EKS pricing](https://aws.amazon.com/eks/pricing/) and [AWS EC2 price example](https://docs.aws.amazon.com/prescriptive-guidance/latest/optimize-costs-microsoft-workloads/right-size-selection.html).

Once live evidence is captured, stop and uninstall the runner service, remove the repo registration using GitHub’s instructions, remove the local deployer kubeconfig, and stop the EC2 workstation from CloudShell or the Console. Confirm the runner is gone and the instance is stopped. Stopping does not remove EBS storage charges. Do not terminate the instance or delete unrelated resources.

## Evidence and submission

Capture original command output/screenshots, not reconstructed results. Do not capture any tokens or credentials. Required Week 9 evidence: node Ready, Deployment 2/2, the NodePort curl, and before/after scale counts. Required Week 10 files:

- `evidence/week10-runner-idle.png`
- `evidence/week10-deploy-green.png`
- `evidence/week10-deploy-red.png`
- `evidence/week10-rollout-undo.txt`
- `evidence/week10-auth-can-i.txt`

Use `./scripts/check-lab.sh lab7` and verify the finished lab and evidence are on `main`. Blackboard is not the submission destination.
