# k8s-local: infraestrutura local com k8s + qemu + virt-manager

Este projeto é um laboratório prático focado na criação e automação de uma infraestrutura virtualizada para Kubernetes rodando localmente. A stack utiliza KVM/QEMU via virt-manager como hipervisor, garantindo um ambiente próximo ao bare-metal para estudos de orquestração, rede e observabilidade.

## Objetivo

Provisionar um cluster Kubernetes funcional, automatizando desde a configuração do Sistema Operacional até o deploy de aplicações e ferramentas de monitoramento.

O projeto abrange:

- Virtualização: Provisionamento de máquinas virtuais (Control Plane, Workers e Monitoramento).
- Automação: Uso de Ansible para configuração de nós e scripts Bash para bootstrap do cluster.
- Rede: Implementação do Cilium para conectividade entre pods e configuração ideal de rede no virt-manager.
- Observabilidade: Stack com Prometheus, Grafana, Node-Exporter e Alertmanager.

## To-do list

- [ ] Revisar os arquivos de deployment para o Kubernetes
- [ ] Revisar os scripts `.sh` de bootstrap do Control Plane e dos Nodes.
- [ ] Implementar Playbooks do Ansible para configuração base do SO.
- [ ] Validar a instalação do CNI Cilium via script.
