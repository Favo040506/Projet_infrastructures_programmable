variable "name_prefix" {
  description = "Préfixe de nommage, ex. heh-dev"
  type        = string
}

variable "project_name" {
  description = "Nom du projet affiché sur la page Nginx"
  type        = string
}

variable "environment" {
  description = "Nom de l'environnement (dev, staging, prod)"
  type        = string
}

variable "vpc_id" {
  description = "VPC dans lequel créer le security group"
  type        = string
}

variable "subnet_id" {
  description = "Sous-réseau public de l'instance"
  type        = string
}

variable "instance_type" {
  description = "Type d'instance EC2"
  type        = string
}