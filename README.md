# Hybrid-Cloud Zero-Trust Lab

Laboratoire de sécurité hybride reliant une infrastructure **on-premise (Proxmox VE)** à **Microsoft Azure** via un tunnel **WireGuard site-à-site**, avec authentification centralisée (**Keycloak**), proxy Zero-Trust (**Pomerium**), micro-segmentation (**OPNsense**) et supervision SIEM (**Wazuh**).

## Architecture

### Composants
- **Proxmox VE (`pve`)** : hyperviseur on-premise hébergeant le pare-feu et les services de sécurité.
- **OPNsense (`VM 100`)** : pare-feu, routage inter-VLAN, micro-segmentation et terminaison WireGuard (`10.200.0.2`).
- **Keycloak (`VM 201`)** : fournisseur d'identité (SSO, OIDC et MFA / TOTP).
- **Wazuh (`VM 202` — `10.0.40.20`)** : SIEM, détection d'intrusion et `active-response.xml`.
- **Pomerium (`VM 203` — `10.0.30.10`)** : proxy inverse Zero-Trust sensible à l'identité (JWT / politiques d'accès).
- **Azure (`vm-zt-lab` — `10.200.0.1`)** : VM cloud provisionnée par Terraform, reliée au lab via WireGuard.
- **Terraform & Ansible** : Infrastructure as Code (Azure / Proxmox) et automatisation de la configuration.
- **GitHub Actions** : pipeline CI/CD.

### Segmentation réseau
| Réseau | Sous-réseau / IP | Rôle |
| --- | --- | --- |
| **VLAN 10** | Management | Administration de l'infrastructure |
| **VLAN 20** | Users | Postes clients / utilisateurs |
| **VLAN 30** | `10.0.30.0/24` | Applications & Proxy (`Pomerium` : `10.0.30.10`) |
| **VLAN 40** | `10.0.40.0/24` | Sécurité (`Wazuh` : `10.0.40.20`, `Keycloak`) |
| **WireGuard** | `10.200.0.0/24` | Tunnel chiffré Azure (`10.200.0.1`) ↔ OPNsense (`10.200.0.2`) |

## Scénarios validés

- Accès refusé sans identité vérifiée.
- Mouvement latéral bloqué entre VLAN.
- Machine compromise isolée automatiquement.
- Accès applicatif seulement après MFA.

| Scénario | Preuve |
| --- | --- |
| Authentification SSO avec MFA (TOTP) | ![Login TOTP](docs/screenshots/01-login-totp.png) |
| Accès refusé sans identité/rôle vérifié (403) | ![Access Denied](docs/screenshots/02-access-denied-403.png) |
| Injection et vérification de l'identité (JWT) | ![Whoami JWT](docs/screenshots/03-whoami-jwt.png) |
| Tunnel hybride WireGuard actif (Handshake) | ![WireGuard Handshake](docs/screenshots/04-wireguard-handshake.png) |
| Agent cloud Azure connecté au manager Wazuh | ![Agents Active](docs/screenshots/05-agents-active.png) |
| Détection d'attaque brute-force SSH (niveau 7–11) | ![Alert Brute Force](docs/screenshots/06-alert-bruteforce.png) |
| Mouvement latéral / flux interdit bloqué par OPNsense | ![Firewall Drop](docs/screenshots/07-firewall-drop.png) |

> **Note ressources :** Sur `05-agents-active.png`, seul l'agent Azure (`10.200.0.1`) est affiché comme `Active` afin de préserver les ressources locales de l'hôte Proxmox ; les deux autres agents enrôlés sont volontairement éteints (`Disconnected`).

## Structure du dépôt

```text
zero-trust-lab/
├── README.md
├── LICENSE
├── .gitignore
├── .github/
│   └── workflows/
│       ├── terraform.yml
│       ├── ansible-lint.yml
│       └── security-scan.yml
├── docs/
│   ├── architecture.md
│   ├── vlan-plan.md
│   ├── scenarios.md
│   ├── images/
│   │   └── architecture.png
│   └── screenshots/
├── proxmox/
│   ├── network-interfaces.md
│   └── cloud-init-template.md
├── terraform/
│   ├── azure/
│   │   ├── main.tf
│   │   ├── network.tf
│   │   ├── nsg.tf
│   │   ├── vm.tf
│   │   ├── variables.tf
│   │   ├── outputs.tf
│   │   ├── providers.tf
│   │   └── terraform.tfvars.example
│   └── proxmox/
│       ├── main.tf
│       ├── vms.tf
│       └── variables.tf
├── ansible/
│   ├── ansible.cfg
│   ├── inventory/
│   │   ├── hosts.yml
│   │   └── group_vars/
│   ├── playbooks/
│   │   ├── site.yml
│   │   ├── keycloak.yml
│   │   ├── pomerium.yml
│   │   ├── wazuh.yml
│   │   └── wireguard.yml
│   └── roles/
│       ├── common/
│       ├── keycloak/
│       ├── pomerium/
│       ├── wazuh-server/
│       ├── wazuh-agent/
│       └── wireguard/
├── configs/
│   ├── opnsense/
│   │   └── firewall-rules.md
│   ├── keycloak/
│   │   └── realm-export.json
│   ├── pomerium/
│   │   └── config.yaml.example
│   └── wazuh/
│       ├── active-response.xml
│       └── custom-rules.xml
├── scripts/
│   ├── isolate-host.sh
│   └── attack-simulation/
│       ├── nmap-scan.sh
│       └── ssh-bruteforce.sh
└── tests/
    └── scenarios/
        ├── 01-access-denied.md
        ├── 02-lateral-movement.md
        ├── 03-auto-isolation.md
        └── 04-mfa-access.md
```

## Troubleshooting & Retour d'expérience

### 1. Optimisation des ressources sur laptop (i5-12450H / 32 Go RAM)
- **Instabilité CPU (P-Cores / E-Cores)** : l'allocation de 6 vCPU à la VM Proxmox (nested virtualization sous VMware) sur un processeur hybride Intel `i5-12450H` (8 cœurs physiques : P-Cores + E-Cores) provoquait des plantages lors du déploiement de Wazuh.
  - **Solution** : réduction à **4 vCPU** homogènes (affinité forcée sur un même type de cœur) et arrêt des VMs non utilisées selon le scénario testé pour préserver la RAM.
- **Saturation du stockage Proxmox (`local-lvm`)** : malgré 53 % d'espace réellement utilisé dans `wazuh-vm`, le thin pool `data` restait saturé à ~87 %.
  - **Solution** : activation de `discard=on,ssd=1` sur le disque virtuel `scsi0` puis exécution de `sudo fstrim -av` (**23,5 GiB** libérés, pool ramené à **~50 %**).

### 2. Timeout TLS lors de l'enrôlement de l'agent Azure (`SSL error (1)`)
- **Symptôme** : le test TCP sur le port `1515` réussissait (`nc -zv 10.0.40.20 1515`), mais l'enrôlement de l'agent Wazuh échouait systématiquement avec `Client timeout from 10.200.0.1` côté manager.
- **Cause** : problème de **MTU** dans le tunnel WireGuard (confirmé par `ping -M do -s 1380` → 100 % de perte). Les petits paquets TCP passaient, mais les paquets plus volumineux du handshake TLS étaient silencieusement rejetés.
- **Solution** : réduction du **MTU WireGuard à `1280`** des deux côtés (OPNsense et `/etc/wireguard/wg0.conf` sur la VM Azure).

### 3. Timeouts réseau inter-VLAN (OPNsense)
- **Constat** : la majorité des timeouts entre sous-réseaux venaient soit d'une règle de filtrage placée sur la mauvaise interface (en OPNsense, une règle s'applique sur l'interface **entrante** du flux), soit de l'oubli du protocole `HTTPS` (`443`) pour l'accès au dashboard Wazuh.