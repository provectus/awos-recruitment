terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.73.0"
    }
  }
  required_version = ">= 1.14.8, < 2.0.0"
}
