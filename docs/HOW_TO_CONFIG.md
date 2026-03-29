# Guia de Provisionamento: Kubernetes Local com Virt-Manager

Este documento descreve o passo a passo para criar um cluster Kubernetes (K8s) utilizando virtualização nativa Linux (KVM/QEMU) e o gerenciador de rede Cilium.

## 1. Arquitetura do Cluster

O cluster é composto por máquinas virtuais (VMs) rodando Ubuntu Server.

|Hostname|Função|Recursos|
|---|---|---|
|master|control-plane|2 vCPU / 2GB RAM|
|srv-1|control-plane|2 vCPU / 2GB RAM|
|srv-2|control-plane|2 vCPU / 2GB RAM|

## 2. Preparação da Infraestrutura (Virt-Manager)

### 2.1 Rede Virtual (Bridge/NAT)

Crie uma rede isolada no Virt-Manager para o laboratório (ex: k8s-network)

- Modo: NAT ou Isolated
- IPv4 Range: 192.168.100.0/24 ou outro range da escolha
- Domínio da Rede: lab.net (permite acessar master.lab.net)

### 2.2 Provisionamento das VMs

Ao instalar o Ubuntu Server, certifique-se de:

- Habilitar o SSH Server

## 3. Preparação do Sistema Operacional (Base)

Estes passos devem ser executados em todos os nós (Master e Workers)

```bash
# Habilitar encaminhamento de IP (IP Forwarding)
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.ipv4.ip_forward = 1
EOF
sudo sysctl --system

# Carregar módulos do kernel necessários
cat <<EOF | sudo tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
sudo modprobe overlay
sudo modprobe br_netfilter
```

## 4. Instalação do Runtime e Kubernetes

Utilizaremos o containerd como runtime, seguindo os repositórios oficiais da comunidade.

### 4.1 Script de Instalação (k8s/config/base_install.sh)Bash# Adicionar repositório K8s v1.35 (ou estável atual)

```bash
sudo apt-get update && sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.31/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.31/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list

# Instalar pacotes
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl containerd
sudo apt-mark hold kubelet kubeadm kubectl
```

## 5. Inicialização do Cluster (Control Plane)

No nó control-plane, execute:

```bash
sudo kubeadm init --pod-network-cidr=10.244.0.0/16 --apiserver-advertise-address=<IP-DO-MASTER>
```

- Nota: O CIDR 10.244.0.0/16 é o padrão para muitos CNIs, incluindo Cilium e Flannel.

Configuração do Kubeconfig local:

```bash
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
```

## 6. Networking com Cilium

O Cilium substitui o kube-proxy (opcionalmente) e gerencia a comunicação entre pods.

```bash
# Instalar CLI do Cilium
curl -L --remote-name-all https://github.com/cilium/cilium-cli/releases/latest/download/cilium-linux-amd64.tar.gz
sudo tar xzvf cilium-linux-amd64.tar.gz -C /usr/local/bin

# Instalar no cluster
cilium install
```

## 7. Observabilidade (Stack LGTM)

O monitoramento é feito via Prometheus e Grafana. Os manifestos estão em k8s/deployments/monitoring/

- Prometheus: Coleta métricas dos nós via node-exporter
- Grafana: Visualização em dashboards
- Node Exporter

Para aplicar:

```bash
kubectl apply -f k8s/deployments/monitoring/
```

## 8. Troubleshooting Comum

Kubectl não conecta: Verifique se o arquivo ~/.kube/config aponta para o IP real do master e não para 127.0.0.1 (caso esteja acessando de fora da VM).Erro de Cgroup: O containerd e o kubelet devem usar o mesmo driver de cgroup (recomenda-se systemd).CoreDNS em Pending: Geralmente indica que o CNI (Cilium) não foi instalado corretamente

## Próximos Passos

- [ ] Automatizar a criação das VMs com Ansible + Libvirt module
- [ ] Implementar um Ingress Controller
