variable "aws_region" {
  description = "Région AWS"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Nom de l'environnement"
  type        = string
}

variable "project_name" {
  description = "Nom du projet affiché sur la page Nginx"
  type        = string
}

variable "instance_type" {
  description = "Type d'instance EC2"
  type        = string
}