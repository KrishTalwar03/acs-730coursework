# Assignment 2 report

## Introduction

This experiment compares a web service configured after EC2 launch with the same service started from a golden AMI. Both paths use the same Ansible role, base image, instance type, security group and readiness check.

## Task 7. Deployment comparison

| Deployment | Boot to ready |
| --- | --- |
| Configure with Ansible after launch | Pending AWS measurement |
| Launch from the golden AMI | Pending AWS measurement |

The timer starts when RunInstances returns and stops at the first HTTP 200 response containing the Assignment 2 landing page. This captures package installation and configuration on the Ansible path. The golden AMI moves that work into a separate image build and pays for it once per image release.

For an Auto Scaling group, a versioned AMI makes scale-out independent of the package repository at launch. An image rollout requires rebuilding and validating the AMI, updating the launch template and replacing the running instances. Converging existing instances with Ansible can deliver an urgent patch in place, but future launches can see different upstream packages unless the versions are pinned or provided by a controlled repository.

## Conclusion

The provisional choice is a golden AMI for repeated scale-out and Ansible convergence for a small fleet that needs in-place updates. Finalize the recommendation after recording the measured times and the bake duration.
