# ACS730 Lab 7: Kubernetes and CI/CD

## Week 9: Kubernetes fundamentals

- **Tool versions:** kubectl v1.31.1, kind v0.24.0, and kubeconform v0.8.0. The kind node runs Kubernetes v1.31.0. Pinning keeps the workstation and CI reproducible and avoids version skew.
- **Why kind, not EKS:** The Learner Lab has a USD $50 budget for the term, and eks:CreateCluster is permitted. An EKS control plane alone costs USD $0.10 per hour, about $73 over 730 hours before workers. The existing t3.large workstation costs about $0.0832 per hour in us-east-1, roughly $2 a day before extras, so I ran kind on the workstation only while working. This is a cost decision, not a permission limitation.
- **Labels and selectors:** The Deployment selector matches its Pod template labels. The Service independently matches those labels for its endpoints. A mismatch in the Deployment selector and template is rejected; a mismatched Service selector can leave healthy Pods but no endpoints.

The rebuild script recreates the kind cluster, builds and loads the Week 4 image, creates the namespace first, then applies the manifests. I used v1 instead of latest to identify the build. The Pods had ErrImagePull before kind load because the node has its own image store. After loading, the Deployment reached 2/2 and the app returned HTTP 200 through the loopback NodePort on 30080. Scaling produced 2/2 to 4/4; the controller replaced four deleted Pods, and I scaled back to 2/2 for Week 10.

## Experiments

1. **ConfigMap:** I predicted existing Pods would keep LOG_LEVEL=info until replaced. They still printed info after I applied debug; after a rollout restart they printed debug. I restored info and restarted again. Environment values from a ConfigMap are read at container startup.
2. **LoadBalancer on kind:** I predicted EXTERNAL-IP would remain pending. It stayed pending for two minutes, both endpoints remained listed, and the Service had no events. kind lacks a cloud load balancer controller in this setup; EKS with a configured controller can provision one. I restored the NodePort Service.
