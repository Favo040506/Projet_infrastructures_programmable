project              = "heh"
env                  = "staging"
region               = "us-east-1"
vpc_cidr             = "10.20.0.0/16"
availability_zones   = ["us-east-1a", "us-east-1b"]
public_subnet_cidrs  = ["10.10.101.0/24", "10.10.102.0/24"]
private_subnet_cidrs = ["10.10.1.0/24", "10.10.2.0/24"]
single_nat_gateway   = true