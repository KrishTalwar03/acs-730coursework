# ACS730 Lab 7: Kubernetes and CI/CD

## Week 9: Kubernetes fundamentals

- **Tool versions:** kubectl v1.31.1, kind v0.24.0, and kubeconform v0.8.0. The kind node runs Kubernetes v1.31.0. Pinning keeps the workstation and CI reproducible and avoids version skew.
- **Why kind, not EKS:** The Learner Lab has a USD $50 budget for the term, and eks:CreateCluster is permitted. An EKS control plane alone costs USD $0.10 per hour, about $73 over 730 hours before workers. The existing t3.large workstation costs about $0.0832 per hour in us-east-1, roughly $2 a day before extras, so I ran kind on the workstation only while working. This is a cost decision, not a permission limitation.
- **Labels and selectors:** The Deployment selector matches its Pod template labels. The Service independently matches those labels for its endpoints. A mismatch in the Deployment selector and template is rejected; a mismatched Service selector can leave healthy Pods but no endpoints.

The rebuild script recreates the kind cluster, builds and loads the Week 4 image, creates the namespace first, then applies the manifests. I used v1 instead of latest to identify the build. The Pods had ErrImagePull before kind load because the node has its own image store. After loading, the Deployment reached 2/2 and the app returned HTTP 200 through the loopback NodePort on 30080. Scaling produced 2/2 to 4/4; the controller replaced four deleted Pods, and I scaled back to 2/2 for Week 10.

## Experiments

1. **ConfigMap:** I predicted existing Pods would keep LOG_LEVEL=info until replaced. They still printed info after I applied debug; after a rollout restart they printed debug. I restored info and restarted again. Environment values from a ConfigMap are read at container startup.
2. **LoadBalancer on kind:** I predicted EXTERNAL-IP would remain pending. It stayed pending for two minutes, both endpoints remained listed, and the Service had no events. kind lacks a cloud load balancer controller in this setup; EKS with a configured controller can provision one. I restored the NodePort Service.

## Week 10: Verified deployments

A GitHub-hosted runner cannot reach the kind API or NodePort because both are bound to loopback on the EC2 workstation. Permissions do not create a network route. The GitHub-hosted PR job validates YAML, while the self-hosted job deploys from main.

The lab7-deployer ServiceAccount can patch Deployments and update ConfigMaps, but the checks denied deleting Deployments, reading Secrets, creating Namespaces, and deleting Nodes. The kubelet resolves the APP_TOKEN Secret reference for the Pods; the pipeline cannot directly read that Secret.

A fork PR must never trigger deployment on the self-hosted runner. The deploy job is limited to main, never uses pull_request, and authenticates to Kubernetes with a scoped identity. Residual risk: anyone who can get code onto main can still run commands as ec2-user, which has Docker access and the instance profile. Kubernetes RBAC does not limit host privileges; a disposable runner would reduce that exposure. The lab runner is removed at teardown.

The image update alone does not prove success. A separate rollout status step checks readiness and fails on timeout. The first deploy was green. Changing the readiness path made the rollout time out, while the old Pods kept serving health checks. The first undo selected another broken revision because applying the manifest and setting the image created separate revisions. Undoing to known-good revision 4 restored /healthz and 2/2 replicas. Rollback only fixed the live cluster; this commit fixes the probe in Git.
