# 每個環境一個專案
resource "google_project" "env" {
  for_each = var.envs

  name                = "harbourline-${each.key}"
  project_id          = "hl-${each.key}-${var.suffix}"
  billing_account     = var.billing_account
  auto_create_network = var.create_default_network
  deletion_policy     = var.deletion_policy
  org_id              = "629839854894"
}

# 開 Compute Engine API
resource "google_project_service" "compute" {
  for_each = var.envs

  project            = google_project.env[each.key].project_id
  service            = "compute.googleapis.com"
  disable_on_destroy = false
}
