output "instance_id" {
  value = module.application.instance_id
}

output "public_ip" {
  value = module.application.public_ip
}

output "url" {
  value = "http://${module.application.public_ip}"
}