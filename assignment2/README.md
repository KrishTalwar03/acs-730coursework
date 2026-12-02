# ACS730 Assignment 2

Terraform deploys two Amazon Linux 2023 targets. The Ansible inventory discovers them by tags and connects through Session Manager. Packer builds the same role on the same base AMI using Session Manager as its transport.

## Prepare the workstation

Use Packer 1.11.2, Terraform 1.10.3, the AWS CLI, jq, the Session Manager plugin and an Ansible controller with Python 3.10 or later and ansible-core 2.17. Install the collection with `ansible-galaxy collection install -r assignment2/ansible/requirements.yml`, and install boto3 and botocore in the controller environment.

The existing state bucket is defined in terraform/backend.hcl with a separate Assignment 2 key. Use a private transfer bucket in us-east-1 with versioning disabled for Ansible module transfers. If your Lab 6 transfer bucket still exists and meets those conditions, it can be reused. Export its name as `ASSIGNMENT2_SSM_BUCKET` and set the GitHub Actions repository variable of the same name.

## Deploy and capture evidence

Run commands from the repository root with Bash. Keep Terraform and Ansible logs outside evidence until checked for instance IDs and addresses. Inventory host aliases are EC2 Name tags. The AMI ID is expected in the Packer evidence.

```bash
set -euo pipefail
mkdir -p assignment2/evidence
terraform -chdir=assignment2/terraform init -backend-config=backend.hcl
terraform -chdir=assignment2/terraform apply
cd assignment2/ansible
ansible-inventory --graph | tee ../evidence/inventory-graph.txt
find roles/webserver -type f | sort | tee ../evidence/role-tree.txt
ansible-playbook site.yml --limit assignment2_web | tee ../evidence/idempotency-run1.txt
ansible-playbook site.yml --limit assignment2_web | tee ../evidence/idempotency-run2.txt
ansible assignment2_web -b -m ansible.builtin.command -a 'cat /usr/share/nginx/html/index.html' | tee ../evidence/template-rendered.txt
cd ../..
```

Before the first playbook run, confirm the inventory shows two targets and both respond to `ansible assignment2_web -m ansible.builtin.ping` from the Ansible directory. Verify zero changes and zero failures on both hosts in the second run.

Once the workflow is available on the default branch, refresh repository-level AWS session credentials with `bash <(sed 's/\r$//' scripts/refresh-gha-creds.sh) KrishTalwar03/acs-730coursework` before manually dispatching **Assignment 2 deploy**. Capture **pipeline-run.png** after the job succeeds, with Terraform apply and Converge with Ansible visible together under the green job check. Pushes touching assignment2 run validation. The playbook syntax check uses a local placeholder; deployment discovers its targets from EC2 tags. A push to the assignment2 branch also deploys when the repository variable ASSIGNMENT2_DEPLOY_ON_PUSH is set to true. Enable it for the evidence run and remove it afterward.

## Bake and measure from EC2

```bash
export AWS_DEFAULT_REGION=us-east-1
export PKR_VAR_security_group_id="$(terraform -chdir=assignment2/terraform output -raw security_group_id)"
export PKR_VAR_source_ami="$(terraform -chdir=assignment2/terraform output -raw source_ami)"
export PKR_VAR_subnet_id="$(terraform -chdir=assignment2/terraform output -raw subnet_id)"
(
  cd assignment2/packer
  packer init .
  packer validate .
  packer build -color=false . 2>&1 |
    sed -E 's/i-[0-9a-f]{8,17}/[instance ID redacted]/g; s/([0-9]{1,3}\.){3}[0-9]{1,3}/[IP redacted]/g' |
    tee ../evidence/packer-build.txt
)
GOLDEN_AMI="$(jq -er '.builds[-1].artifact_id | split(":")[-1]' assignment2/packer/packer-manifest.json)"
aws ec2 describe-images --image-ids "$GOLDEN_AMI" --output json > assignment2/evidence/ami-describe.json
bash assignment2/scripts/benchmark.sh ansible "$PKR_VAR_source_ami" "$PKR_VAR_security_group_id" "$PKR_VAR_subnet_id" | tee assignment2/evidence/boot-to-ready-ansible.txt
bash assignment2/scripts/benchmark.sh golden "$GOLDEN_AMI" "$PKR_VAR_security_group_id" "$PKR_VAR_subnet_id" | tee assignment2/evidence/boot-to-ready-golden.txt
```

Record the measured times in REPORT.md. Verify all ten evidence files are present and nonempty before teardown. Inspect the AMI describe output for fields that identify the source instance, and redact instance IDs if present.

## Teardown after evidence capture

Read the golden image's snapshot IDs from its saved describe output. Deregister the Assignment 2 AMI, then delete its backing snapshots. Destroy the Assignment 2 Terraform state resources with `terraform -chdir=assignment2/terraform destroy`, and use the course cleanup checker. Retain the shared Terraform state bucket and use the AWS console to check for leftovers if a Packer build failed.
