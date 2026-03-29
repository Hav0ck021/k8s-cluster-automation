#!/bin/bash
sudo apt-get update

sudo apt-get install -y apt-transport-https ca-certificates curl gpg

curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.35/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.35/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list

sudo apt-get update
sudo apt-get install -y kubelet kubectl containerd
sudo apt-mark hold kubelet kubectl containerd

sudo systemctl enable --now kubelet

sudo sysctl net.ipv4.ip_forward=1
# in root user
sudo su
sysctl -a > /etc/sysctl.conf
sysctl --system
exit