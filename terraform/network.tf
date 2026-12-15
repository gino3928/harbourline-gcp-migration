resource "google_compute_network" "vpc" {
  for_each = var.envs

  project                 = google_project.env[each.key].project_id
  name                    = "hl-vpc"
  auto_create_subnetworks = false
  depends_on              = [google_project_service.compute]
}

resource "google_compute_subnetwork" "app" {
  for_each = var.envs

  project                  = google_project.env[each.key].project_id
  name                     = "hl-app"
  region                   = var.region
  network                  = google_compute_network.vpc[each.key].id
  ip_cidr_range            = each.value
  private_ip_google_access = true
}

resource "google_compute_firewall" "allow_admin_ssh" {
  for_each = var.envs

  project       = google_project.env[each.key].project_id
  name          = "hl-allow-admin-ssh"
  network       = google_compute_network.vpc[each.key].id
  direction     = "INGRESS"
  source_ranges = var.admin_source_ranges
  target_tags   = ["admin-ssh"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  log_config {
    metadata = "INCLUDE_ALL_METADATA"
  }
}
