terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # `stack_set_instance_region` is provider v6+ (`region` is deprecated there), and
      # `data.aws_region.current.region` likewise replaces the deprecated `.name`.
      version = ">= 6.0"
    }
  }
}

# No `provider` block on purpose. A module inherits the caller's provider — declaring one
# here would collide with the root module's and make this uncomposable, which is the whole
# reason this module exists.
