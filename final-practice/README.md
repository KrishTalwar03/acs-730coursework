# Final Practice -- Starter Project

A small Kubernetes-deployed application with a broken pipeline and
configuration. Your job is described in `assessments/Final-Practice.md`; this
file only tells you what is here.

## What is in this folder

| Path | What it is |
|---|---|
| `app/` | The application: `/` and `/healthz`, plus its Dockerfile. **Correct -- do not change it.** It is the ground truth for which port the app listens on. |
| `ansible/site.yml` | Configures the application host. |
| `ansible/ansible.cfg` | Ansible defaults. **Correct.** |
| `ansible/inventory/hosts.yml` | The test target: your own workstation, over a `local` connection. **Correct.** |
| `k8s/namespace.yaml` | Namespace `acs730-final`. **Correct.** |
| `k8s/configmap.yaml` | Application environment. **Correct.** |
| `k8s/service.yaml` | NodePort Service on 30080. **Correct.** |
| `k8s/deployment.yaml` | The Deployment. |
| `terraform/main.tf` | The supporting AWS network. It is valid Terraform. That is not the same as safe Terraform. |
| `NOTES.md` | Where your written answer goes. |
| `evidence/` | Where your command output and screenshots go. |

## Commands you will want

```bash
# Ansible (run from final-practice/ansible)
set -o pipefail
ansible-playbook -i inventory/hosts.yml site.yml | tee ../evidence/idempotency-run1.txt
ansible-playbook -i inventory/hosts.yml site.yml | tee ../evidence/idempotency-run2.txt

# Kubernetes
docker build -t acs730-web:final-practice final-practice/app
kind load docker-image acs730-web:final-practice --name acs730
kubectl apply -f final-practice/k8s/namespace.yaml
kubectl apply -f final-practice/k8s/
kubectl -n acs730-final get pods
kubectl -n acs730-final describe pod -l app=acs730-web
kubectl -n acs730-final get events --sort-by=.lastTimestamp

# Terraform and the scanner
(cd final-practice/terraform && terraform init -backend=false && terraform validate)
tfsec final-practice/terraform --minimum-severity HIGH --no-color
```

`kubectl describe` and `kubectl get events` are where Kubernetes tells you what
is actually wrong. Read them before you change anything.

## Workflow

`final-practice-deploy.yml` belongs at the **root of your course repository**,
in `.github/workflows/`, not in this folder -- GitHub only reads workflows from
there. Its `deploy` job runs on your **self-hosted runner**, so that runner has
to be up before the workflow can do anything.

The `security scan` job blocks deployment on high and critical findings. In
the course repository's branch rules, add `security scan` as a required status
check if merges into `main` must also be blocked on that job.

## Monitoring

From the repository root, on the same kind cluster as the application, run the
following to install Prometheus, kube-state-metrics and Grafana for the panel.

```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm upgrade --install acs730-monitoring prometheus-community/kube-prometheus-stack \
  --version 69.8.2 --namespace acs730-monitoring --create-namespace \
  --values final-practice/monitoring/values.yaml --wait --timeout 8m
kubectl -n acs730-monitoring apply -f final-practice/monitoring/grafana.yaml
kubectl -n acs730-monitoring port-forward svc/acs730-monitoring-grafana 3000:80
```

In Grafana, open **ACS730 application health** and the linked alert for the
**Unavailable Deployment replicas** panel.
