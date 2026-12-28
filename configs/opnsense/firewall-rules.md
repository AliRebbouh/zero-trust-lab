# Règles pare-feu OPNsense (Zero-Trust Lab)

Principe : tout refuser par défaut, autoriser uniquement les flux nécessaires.

## Interfaces

| Interface | VLAN | Réseau | Rôle |
|---|---|---|---|
| WAN | - | 192.168.217.129 | Accès extérieur |
| MGMT | 10 | 10.0.10.0/24 | Administration |
| USERS | 20 | 10.0.20.0/24 | Utilisateurs |
| APPS | 30 | 10.0.30.0/24 | Pomerium (10.0.30.10) |
| SEC | 40 | 10.0.40.0/24 | Keycloak (10.0.40.10), Wazuh (10.0.40.20) |
| WireGuard | - | 10.200.0.0/24 | Tunnel vers Azure (10.200.0.1) |

## USERS

| Action | Source | Destination | Port | Objet |
|---|---|---|---|---|
| Pass | USERS net | 10.0.30.10 | TCP 443 | Applications via Pomerium |
| Pass | USERS net | 10.0.40.10 | TCP 8080 | Authentification Keycloak |
| Block | USERS net | any | any | Refus par défaut |

## APPS

| Action | Source | Destination | Port | Objet |
|---|---|---|---|---|
| Pass | 10.0.30.10 | 10.0.40.10 | TCP 8080 | OIDC Pomerium vers Keycloak |
| Pass | 10.0.30.10 | 10.0.40.20 | TCP 1514, 1515 | Agent Wazuh (à vérifier) |

## WireGuard

| Action | Source | Destination | Port | Objet |
|---|---|---|---|---|
| Pass | 10.200.0.1 | 10.0.40.20 | TCP 1514, 1515 | Agent Wazuh Azure (à vérifier) |

## WAN

| Action | Source | Destination | Port | Objet |
|---|---|---|---|---|
| Pass | Poste admin | 10.0.40.20 | TCP 443 | Dashboard Wazuh (à vérifier) |

## LAN, MGMT, SEC

Aucune règle permanente connue (SEC : à vérifier). Keycloak et Wazuh partagent VLAN 40 : leur trafic ne traverse pas OPNsense.

## Règles temporaires (supprimées)

- Test ping ICMP sur WireGuard.
- Règle SSH pour simulation d'attaque.
- Règles `TEMP` de configuration.

## Hors OPNsense

NSG Azure `nsg-zt-lab` : UDP 51820 pour WireGuard.