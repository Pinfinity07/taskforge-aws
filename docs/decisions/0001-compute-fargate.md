# 0001: ECS Fargate for compute

**Status:** accepted

## Context
Two small stateless containers (Node API, nginx static client). One person operates them. The first version ran on one EC2 host that I had to patch myself.

## Options
- **ECS on EC2:** cheapest per vCPU at steady load and gives host access, but I'm back to patching AMIs, sizing the cluster and managing capacity providers.
- **EKS:** a fixed hourly control-plane fee before any workload runs, plus nodes or Fargate on top. That's a lot of moving parts for two services.
- **ECS Fargate:** no hosts to patch, billed per task vCPU/GB, native ALB and circuit-breaker integration.

## Decision
Fargate, on **ARM64**: **44% cheaper** than x86 in Mumbai ($0.0238 against $0.0426 per vCPU-hour; the 20% usually quoted is for US regions), and images build natively on an M-series Mac instead of under emulation.

## Cost of this choice
- Higher per-unit price than EC2 at sustained load.
- No host access: no SSH, no kernel tuning, no daemonsets. Debugging goes through ECS Exec and logs.
- Fixed CPU/memory combinations, so I can't size tasks exactly.

## When I'd revisit
Steady load high enough that reserved EC2 capacity is clearly cheaper, a need for GPUs or host-level agents, or enough services that Kubernetes tooling pays for itself.
