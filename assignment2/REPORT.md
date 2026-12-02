# Assignment 2 report

## Introduction

This experiment compares a web service configured after EC2 launch with the same service started from a golden AMI. Both paths use the same Ansible role, base image, instance type, security group and readiness check.

## Task 7. Deployment comparison

| Deployment | Boot to ready |
| --- | --- |
| Configure with Ansible after launch | 62 seconds |
| Launch from the golden AMI | 22 seconds |

The timer starts when RunInstances returns and stops at the first HTTP 200 response containing the Assignment 2 landing page. This captures package installation and configuration on the Ansible path. The golden AMI moves that work into a separate image build and pays for it once per image release. In this trial the AMI reached readiness 40 seconds sooner, a 65% reduction in launch-to-ready time. The image build took 5 minutes 2 seconds and ran separately from either launch. Both measurements are single trials and can vary with EC2 startup, SSM registration and package repository response times.

For an Auto Scaling group, a versioned AMI makes scale-out independent of the package repository at launch. An image rollout requires rebuilding and validating the AMI, updating the launch template and replacing the running instances. Converging existing instances with Ansible can deliver an urgent patch in place, but future launches can see different upstream packages unless the versions are pinned or provided by a controlled repository.

## Conclusion

I would use a versioned golden AMI for an Auto Scaling group because each new instance reached readiness 40 seconds sooner in this test and could start without pulling packages. For a handful of long-lived servers, I would use Ansible convergence and apply routine patches in place. The 5-minute build and subsequent instance replacement are worthwhile when many launches reuse the image.
