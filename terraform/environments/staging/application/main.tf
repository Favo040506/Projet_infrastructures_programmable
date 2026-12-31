provider "aws" {
  region = var.aws_region
}

# Lit les sorties du composant network (état stocké dans S3)
data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = "heh-tfstate-staging-flavio-heh"
    key    = "network/terraform.tfstate"
    region = "us-east-1"
  }
}

module "application" {
  source = "../../../modules/application"

  name_prefix   = "heh-${var.environment}"
  project_name  = var.project_name
  environment   = var.environment
  instance_type = var.instance_type

  vpc_id    = data.terraform_remote_state.network.outputs.vpc_id
  subnet_id = data.terraform_remote_state.network.outputs.public_subnet_ids[0]
}