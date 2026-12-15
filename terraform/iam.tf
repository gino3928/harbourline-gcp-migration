# 程式自己的身分：先建好，還不給任何權限
resource "google_service_account" "app" {
  for_each = var.envs

  project      = google_project.env[each.key].project_id
  account_id   = "clinic-app"
  display_name = "Clinic web app (${each.key})"
}
