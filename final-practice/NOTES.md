# Final Practice Notes

The Grafana panel tracks desired minus available replicas, so the rejected Deployment would have shown no Deployment data and a Deployment stuck on its readiness probe would have shown a shortfall of two replicas.
The alert fires on any shortfall lasting two minutes because losing even one of the two replicas reduces redundancy, while a brief readiness delay can occur during startup.
