#!/bin/bash

# devem ser executados no control-plane
# para coletar o token
sudo kubeadm token list

# para coletar o token-cert
sudo cat /etc/kubernetes/pki/ca.crt | openssl x509 -pubkey  | openssl rsa -pubin -outform der 2>/dev/null | \
   openssl dgst -sha256 -hex | sed 's/^.* //'