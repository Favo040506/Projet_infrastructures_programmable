data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }
}

resource "aws_security_group" "web" {
  name        = "${var.name_prefix}-web-sg"
  description = "HTTP entrant uniquement"
  vpc_id      = var.vpc_id

  tags = {
    Name = "${var.name_prefix}-web-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  #checkov:skip=CKV_AWS_260:HTTP 80 ouvert à Internet volontairement (exigence du projet, pas de SSH)
  security_group_id = aws_security_group.web.id
  description       = "HTTP entrant depuis Internet"
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  description       = "Tout le trafic sortant"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_instance" "web" {
  #checkov:skip=CKV_AWS_88:Instance web volontairement joignable depuis Internet (exigence du projet)
  #checkov:skip=CKV_AWS_126:Monitoring détaillé payant, budget limité à 50 $
  #checkov:skip=CKV2_AWS_41:Nginx n'appelle aucun service AWS, aucun rôle IAM nécessaire
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  ebs_optimized               = true
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true

  user_data = templatefile("${path.module}/templates/user_data.sh.tpl", {
    project_name = var.project_name
    environment  = var.environment
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    encrypted = true
  }

  tags = {
    Name = "${var.name_prefix}-web"
  }
}