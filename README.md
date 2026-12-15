# Projet Infrastructures programmables (HEH, Bloc 3)

Déploiement d'une infrastructure AWS avec Terraform, puis automatisation avec GitHub Actions.

> **État au 14/12/2026** : fiche 1 terminée, fiche 2 en cours (réseau `dev` déployé et testé, module `application` écrit mais pas encore testé). Présentation prévue le 08/01/2027.

## 1. Objectif

Créer, pour trois environnements (`dev`, `staging`, `prod`), une infrastructure AWS à partir d'un **seul code Terraform**. Seules les valeurs des variables changent d'un environnement à l'autre.

- Région : `us-east-1`
- Zones de disponibilité : `us-east-1a` et `us-east-1b`
- Nommage : préfixe `heh-<env>` pour toutes les ressources
- Workflow Git : GitHub Flow (branche `feature/...`, Pull Request, fusion dans `main`)

## 2. Architecture

Pour chaque environnement :

| Composant | Détail |
|---|---|
| VPC | CIDR propre à l'environnement |
| Sous-réseaux publics | 2 (un par zone), /24 |
| Sous-réseaux privés | 2 (un par zone), /24 |
| Internet Gateway | Une, rattachée au VPC |
| NAT Gateway | Une seule (`dev`, `staging`) ou une par zone (`prod`) |
| Security group | HTTP 80 entrant uniquement, pas de SSH, tout le trafic sortant autorisé |
| EC2 | Nginx, page affichant « `<projet> - <environnement>` » |

Principe de fonctionnement :

- Les sous-réseaux **publics** ont une route `0.0.0.0/0` vers l'Internet Gateway.
- Les NAT Gateways sont placées dans les sous-réseaux **publics** et disposent d'une IP élastique.
- Les sous-réseaux **privés** ont une route `0.0.0.0/0` vers la NAT Gateway : leurs instances peuvent sortir vers Internet, mais ne sont pas joignables depuis l'extérieur.

> [À compléter : schéma de l'architecture]

## 3. Paramètres par environnement

| Paramètre | dev | staging | prod |
|---|---|---|---|
| `vpc_cidr` | 10.10.0.0/16 | 10.20.0.0/16 | 10.30.0.0/16 |
| `single_nat_gateway` | true | true | false |
| `instance_type` | t3.micro | t3.small | t3.medium |

Sous-réseaux de `dev` :

| Type | Zone a | Zone b |
|---|---|---|
| Publics | 10.10.101.0/24 | 10.10.102.0/24 |
| Privés | 10.10.1.0/24 | 10.10.2.0/24 |

## 4. Structure du dépôt

```
.
├── scripts/
│   └── create_bucket.sh          # création des buckets d'état (amorçage)
├── terraform/
│   ├── modules/
│   │   ├── network/              # VPC, sous-réseaux, IGW, EIP, NAT, routes
│   │   └── application/          # security group, EC2, Nginx (templates/user_data.sh.tpl)
│   └── environments/
│       └── dev/
│           ├── network/          # appelle le module network
│           └── application/      # appelle le module application
├── docs/
│   └── journal_ia.md             # journal d'usage de l'IA
└── README.md
```

Chaque environnement est séparé en deux **composants** (`network`, `application`), chacun avec son propre fichier d'état. `application` lit les sorties de `network` avec `terraform_remote_state`.

## 5. State distant

L'état Terraform est stocké dans S3, chiffré, avec un bucket par environnement :

| Environnement | Bucket |
|---|---|
| dev | `heh-tfstate-dev-flavio-heh` |
| staging | `heh-tfstate-staging-flavio-heh` |
| prod | `heh-tfstate-prod-flavio-heh` |

- Un fichier d'état par composant : `network/terraform.tfstate`, `application/terraform.tfstate`.
- Options du backend : `encrypt = true` et `use_lockfile = true` (verrouillage de l'état dans S3).
- Les buckets sont créés par `scripts/create_bucket.sh` (versioning, chiffrement AES256, blocage de l'accès public). C'est la seule ressource non créée par Terraform, car le backend doit exister avant le premier `terraform init`.
- Le suffixe `-flavio-heh` est nécessaire parce que les noms de buckets S3 sont uniques au monde et que `heh-tfstate-dev` était déjà pris.

## 6. Prérequis

- Terraform v1.17.3
- Provider AWS `~> 6.0` (version installée : 6.75.0, figée dans `.terraform.lock.hcl`)
- AWS CLI configurée avec les identifiants temporaires du Learner Lab
- Windows avec PowerShell ou Git Bash

## 7. Déploiement de l'environnement `dev`

### Étape 0 : buckets d'état (une seule fois)

```bash
bash scripts/create_bucket.sh
```

### Étape 1 : réseau

```powershell
cd terraform/environments/dev/network
terraform init
terraform plan
terraform apply
terraform output
```

Résultat obtenu : 15 ressources créées, second `plan` sans changement, une seule NAT Gateway située dans un sous-réseau public, fichier d'état présent dans S3.

### Étape 2 : application

```powershell
cd terraform/environments/dev/application
terraform init
terraform validate
terraform plan
terraform apply
terraform output
```

Le composant `application` lit le VPC et les sous-réseaux publics de `network` via `terraform_remote_state` (le réseau doit donc être déployé avant).

Résultat obtenu : 4 ressources créées (security group, règle entrante HTTP 80, règle sortante, instance EC2). La page `http://<IP publique>` affiche « Infrastructures programmables - dev ».

![alt text](image.png)

### Destruction (à faire à chaque fin de séance)

```powershell
# d'abord application, puis network
cd terraform/environments/dev/application
terraform destroy
cd ../network
terraform destroy
```


## 8. Choix techniques

- **Un seul code, trois environnements** : les différences passent uniquement par les variables (`terraform.tfvars`).
- **Une NAT en `dev` et `staging`** : réduit le coût. Si la zone de la NAT tombe, les sous-réseaux privés perdent l'accès sortant.
- **Une NAT par zone en `prod`** : haute disponibilité, au prix d'un coût plus élevé.
- **Pas de SSH** : le security group n'ouvre que le port 80, ce qui réduit la surface d'attaque.
- **`.terraform.lock.hcl` versionné** : tout le monde (et le pipeline CI) utilise les mêmes versions de providers.
- **`.tfvars` versionnés** : ils ne contiennent que des valeurs de configuration (CIDR, type d'instance), jamais de secrets. L'exclusion par défaut du `.gitignore` a donc été retirée.
- **`*.tpl text eol=lf`** dans `.gitattributes` : évite que le script `user_data` soit enregistré avec des fins de ligne Windows (CRLF), qui feraient échouer l'exécution sur Linux.
- **EC2 durcie** : IMDSv2 obligatoire (`http_tokens = "required"`), disque racine chiffré, aucun accès SSH. L'instance est dans un sous-réseau public avec IP publique uniquement pour pouvoir tester la page en HTTP.

## 9. Coûts

Budget du Learner Lab : 50 $ au total.

- NAT Gateway : 0,045 $/h, plus 0,005 $/h pour son IP publique, soit environ 1,20 $ par 24 h.
- La facturation continue **après la fin de la session du lab**.
- Règle : détruire l'infrastructure après chaque séance de travail.
- Ne pas utiliser le bouton **Reset** du lab : l'état Terraform et les ressources deviendraient incohérents.

## 10. Documentation et suivi

- Journal d'usage de l'IA : [`docs/journal_ia.md`](docs/journal_ia.md)


