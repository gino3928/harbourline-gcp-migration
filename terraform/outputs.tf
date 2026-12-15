output "projects" {
  value = { for k, p in google_project.env : k => p.project_id }
}

output "subnets" {
  value = { for k, s in google_compute_subnetwork.app : k => s.ip_cidr_range }
}
