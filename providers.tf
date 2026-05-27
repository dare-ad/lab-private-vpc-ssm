provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "lab-private-vpc-ssm"
      Env       = "lab"
      Owner     = "dare-ad"
      ManagedBy = "terraform"
      Repo      = "github.com/dare-ad/lab-private-vpc-ssm"
    }
  }
}
