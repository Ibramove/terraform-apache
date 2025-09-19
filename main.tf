terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.29"
    }
  }
}

provider "kubernetes" {
  # Terraform réutilise le kubeconfig actuel (après oc login)
  # Sur Windows, ce chemin fonctionne généralement :
  config_path = "~/.kube/config"
}

variable "page_content" {
  type    = string
  #default = "<html><body style='background-color:lightgreen'><h1>Apache #V1</h1></body></html>"
default = "<html><body style='background-color:lightblue'><h1>Apache V2</h1></body></html>"

}

# Contenu de la page (index.html) via ConfigMap
resource "kubernetes_config_map" "apache_index" {
  metadata {
    name      = "apache-index"
    namespace = "ibra93-dev"
    labels    = { app = "apache-app" }
  }
  data = {
    "index.html" = var.page_content
  }
}

# Déploiement Apache (httpd-24 UBI9) avec montage de index.html
# L'annotation checksum provoque un nouveau déploiement quand page_content change
resource "kubernetes_deployment" "apache" {
  metadata {
    name      = "apache-app"
    namespace = "ibra93-dev"
    labels    = { app = "apache-app" }
  }

  spec {
    replicas = 1

    selector {
      match_labels = { app = "apache-app" }
    }

    template {
      metadata {
        labels = { app = "apache-app" }
        annotations = {
          "checksum/page" = sha1(var.page_content)
        }
      }

      spec {
        container {
          name  = "apache"
          image = "registry.access.redhat.com/ubi9/httpd-24"
          port { container_port = 8080 }

          volume_mount {
            name       = "html"
            mount_path = "/var/www/html/index.html"
            sub_path   = "index.html"
          }
        }

        volume {
          name = "html"
          config_map {
            name = kubernetes_config_map.apache_index.metadata[0].name
          }
        }
      }
    }
  }
}

# Service (ClusterIP) sur le port 8080
resource "kubernetes_service" "apache" {
  metadata {
    name      = "apache-service"
    namespace = "ibra93-dev"
    labels    = { app = "apache-app" }
  }

  spec {
    selector = { app = "apache-app" }
    port {
      port        = 8080
      target_port = 8080
      protocol    = "TCP"
    }
  }
}
