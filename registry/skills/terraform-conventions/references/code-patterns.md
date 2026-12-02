# Code Patterns & Structure

> **Part of:** [terraform-skill](../SKILL.md)
> **Purpose:** Comprehensive patterns for Terraform/OpenTofu code structure and modern features

This document provides detailed code patterns, structure guidelines, and modern Terraform features. For high-level principles, see the [main skill file](../SKILL.md).

---

## Table of Contents

1. [Block Ordering & Structure](#block-ordering--structure)
2. [Count vs For_Each Deep Dive](#count-vs-for_each-deep-dive)
3. [Modern Terraform Features (1.0+)](#modern-terraform-features-10)
4. [Version Management](#version-management)
5. [Refactoring Patterns](#refactoring-patterns)
6. [Locals for Dependency Management](#locals-for-dependency-management)

---

## Block Ordering & Structure

### Resource Block Structure

**Argument ordering:**

1. `count` or `for_each` first (blank line after)
2. Other arguments (alphabetical or logical grouping)
3. `tags` as last real argument
4. `depends_on` after tags (if needed)
5. `lifecycle` at the very end (if needed)

```hcl
# GOOD - Correct ordering with required tags
resource "aws_nat_gateway" "this" {
  count = var.create_nat_gateway ? 1 : 0

  allocation_id = aws_eip.this[0].id
  subnet_id     = aws_subnet.public[0].id

  tags = merge(local.required_tags, {
    Name = "${var.name}-nat"
  })

  depends_on = [aws_internet_gateway.this]

  lifecycle {
    create_before_destroy = true
  }
}

# BAD - Wrong ordering, missing required tags
resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.this[0].id

  tags = { Name = "nat" }

  count = var.create_nat_gateway ? 1 : 0  # Should be first

  subnet_id = aws_subnet.public[0].id

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [aws_internet_gateway.this]  # Should be after tags
}
```

### Variable Definition Structure

**Variable block ordering:**

1. `description` (always required)
2. `type`
3. `default`
4. `sensitive` (when setting to true)
5. `nullable` (when setting to false)
6. `validation`

```hcl
# GOOD - Correct ordering and structure
variable "environment" {
  description = "Environment name for resource tagging"
  type        = string
  default     = "dev"
  nullable    = false

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}
```

### Variable Type Preferences

- Prefer **simple types** (`string`, `number`, `list()`, `map()`) over `object()` unless strict validation needed
- Use `optional()` for optional object attributes (Terraform 1.3+)
- Use `any` to disable validation at certain depths or support multiple types

**Modern variable patterns (Terraform 1.3+):**

```hcl
# GOOD - Using optional() for object attributes
variable "database_config" {
  description = "Database configuration with optional parameters"
  type = object({
    name               = string
    engine             = string
    instance_class     = string
    backup_retention   = optional(number, 7)      # Default: 7
    monitoring_enabled = optional(bool, true)     # Default: true
    tags               = optional(map(string), {}) # Default: {}
  })
}

# Usage - only required fields needed
database_config = {
  name           = "mydb"
  engine         = "mysql"
  instance_class = "db.t3.micro"
  # Optional fields use defaults
}
```

**Complex type example:**

```hcl
# For lists/maps of same type
variable "subnet_configs" {
  description = "Map of subnet configurations"
  type        = map(map(string))  # All values are maps of strings
}

# When types vary, use any
variable "mixed_config" {
  description = "Configuration with varying types"
  type        = any
}
```

### Output Structure

**Pattern:** `{name}_{type}_{attribute}`

```hcl
# GOOD
output "security_group_id" {  # "this_" should be omitted
  description = "The ID of the security group"
  value       = try(aws_security_group.this[0].id, "")
}

output "private_subnet_ids" {  # Plural for list
  description = "List of private subnet IDs"
  value       = aws_subnet.private[*].id
}

# BAD
output "this_security_group_id" {  # Don't prefix with "this_"
  value = aws_security_group.this[0].id
}

output "subnet_id" {  # Should be plural "subnet_ids"
  value = aws_subnet.private[*].id  # Returns list
}
```

---

## Count vs For_Each Deep Dive

### When to use count

**Simple numeric replication:**
```hcl
resource "aws_subnet" "public" {
  count = 3

  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index)
}
```

**Boolean conditions (create or don't):**
```hcl
# GOOD - Boolean condition
resource "aws_nat_gateway" "this" {
  count = var.create_nat_gateway ? 1 : 0
}

# Less preferred - length check
resource "aws_nat_gateway" "this" {
  count = length(var.public_subnets) > 0 ? 1 : 0
}
```

**When order doesn't matter and items won't change**

### When to use for_each

**Reference resources by key:**
```hcl
resource "aws_subnet" "private" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = cidrsubnet(var.vpc_cidr, 4, index(var.availability_zones, each.key))
}

# Reference by key: aws_subnet.private["us-east-1a"]
```

**Items may be added/removed from middle:**
```hcl
# BAD with count - removing middle item recreates all subsequent resources
resource "aws_subnet" "private" {
  count = length(var.availability_zones)

  availability_zone = var.availability_zones[count.index]
  # If var.availability_zones[1] removed, all resources after recreated!
}

# GOOD with for_each - removal only affects that one resource
resource "aws_subnet" "private" {
  for_each = toset(var.availability_zones)

  availability_zone = each.key
  # Removing one AZ only destroys that subnet
}
```

**Creating multiple named resources:**

A resource can set `count` or `for_each`, never both — Terraform rejects the
configuration with "Invalid combination of `count` and `for_each`". When each
key needs more than one instance, flatten the input into one map entry per
instance first, so every instance keeps its own stable address.

```hcl
variable "environments" {
  description = "Per-environment instance settings, keyed by environment name"
  type = map(object({
    instance_type  = string
    instance_count = number
  }))

  default = {
    dev = {
      instance_type  = "t3.micro"
      instance_count = 1
    }
    prod = {
      instance_type  = "t3.large"
      instance_count = 3
    }
  }
}

locals {
  # One entry per instance: { "dev-0" = {...}, "prod-0" = {...}, ... }
  app_instances = merge([
    for environment, config in var.environments : {
      for index in range(config.instance_count) :
      "${environment}-${index}" => {
        environment   = environment
        instance_type = config.instance_type
      }
    }
  ]...)
}

resource "aws_instance" "app" {
  for_each = local.app_instances

  ami           = var.ami_id
  instance_type = each.value.instance_type

  tags = merge(local.required_tags, {
    Name        = "app-${each.key}"
    Environment = each.value.environment
  })
}
```

### Count to For_Each Migration

**When to migrate:** When you need stable resource addressing or items might be added/removed from middle of list.

**Migration steps:**

1. Add `for_each` to resource
2. Use `moved` blocks to preserve existing resources
3. Remove `count` after verifying with `terraform plan`

**Complete example:**

```hcl
# Before (using count)
variable "availability_zones" {
  default = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

resource "aws_subnet" "private" {
  count = length(var.availability_zones)

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone = var.availability_zones[count.index]

  tags = {
    Name = "private-${var.availability_zones[count.index]}"
  }
}

# Reference: aws_subnet.private[0].id

# After (using for_each)
resource "aws_subnet" "private" {
  for_each = toset(var.availability_zones)

  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, index(var.availability_zones, each.key))
  availability_zone = each.key

  tags = {
    Name = "private-${each.key}"
  }
}

# Reference: aws_subnet.private["us-east-1a"].id

# Migration blocks (prevents resource recreation)
moved {
  from = aws_subnet.private[0]
  to   = aws_subnet.private["us-east-1a"]
}

moved {
  from = aws_subnet.private[1]
  to   = aws_subnet.private["us-east-1b"]
}

moved {
  from = aws_subnet.private[2]
  to   = aws_subnet.private["us-east-1c"]
}

# Verify migration:
# terraform plan should show "moved" operations, not destroy/create
```

**Benefits after migration:**
- Removing "us-east-1b" only destroys that subnet (not c)
- Adding new AZ doesn't affect existing subnets
- Resources have stable addresses by AZ name

---

## Modern Terraform Features (1.0+)

### try() Function (Terraform 0.13+)

**Use try() instead of element(concat()):**

```hcl
# GOOD - Modern try() function
output "security_group_id" {
  description = "The ID of the security group"
  value       = try(aws_security_group.this[0].id, "")
}

output "first_subnet_id" {
  description = "ID of first subnet with multiple fallbacks"
  value       = try(
    aws_subnet.public[0].id,
    aws_subnet.private[0].id,
    ""
  )
}

# BAD - Legacy pattern
output "security_group_id" {
  value = element(concat(aws_security_group.this.*.id, [""]), 0)
}
```

### nullable = false (Terraform 1.1+)

**Set nullable = false for non-null variables:**

```hcl
# GOOD (Terraform 1.1+)
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  nullable    = false  # Passing null uses default, not null
  default     = "10.0.0.0/16"
}
```

### optional() with Defaults (Terraform 1.3+)

**Use optional() for object attributes:**

```hcl
# GOOD - Using optional() for object attributes
variable "database_config" {
  description = "Database configuration with optional parameters"
  type = object({
    name               = string
    engine             = string
    instance_class     = string
    backup_retention   = optional(number, 7)      # Default: 7
    monitoring_enabled = optional(bool, true)     # Default: true
    tags               = optional(map(string), {}) # Default: {}
  })
}

# Usage - only required fields needed
database_config = {
  name           = "mydb"
  engine         = "mysql"
  instance_class = "db.t3.micro"
  # Optional fields use defaults
}
```

### Moved Blocks (Terraform 1.1+)

**Rename resources without destroy/recreate:**

```hcl
# Rename a resource
moved {
  from = aws_instance.web_server
  to   = aws_instance.web
}

# Rename a module
moved {
  from = module.old_module_name
  to   = module.new_module_name
}

# Move resource into for_each
moved {
  from = aws_subnet.private[0]
  to   = aws_subnet.private["us-east-1a"]
}
```

### Provider-Defined Functions (Terraform 1.8+)

**Use provider-specific functions for data transformation:**

```hcl
# AWS provider function example
data "aws_partition" "current" {}

locals {
  # Provider function (Terraform 1.8+):
  # arn_build(partition, service, region, account_id, resource)
  # S3 bucket ARNs carry no region or account, so those two are empty strings.
  bucket_arn = provider::aws::arn_build(data.aws_partition.current.partition, "s3", "", "", "my-bucket")
}

# Check provider documentation for available functions
# Common providers adding functions: AWS, Azure, Google Cloud
```

### Cross-Variable Validation (Terraform 1.9+)

**Reference other variables in validation blocks:**

```hcl
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "storage_size" {
  description = "Storage size in GB"
  type        = number

  validation {
    # Can reference var.instance_type in Terraform 1.9+
    condition = !(
      var.instance_type == "db.t3.micro" &&
      var.storage_size > 1000
    )
    error_message = "Micro instances cannot have storage > 1000 GB"
  }
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "backup_retention" {
  description = "Backup retention period in days"
  type        = number

  validation {
    # Production requires longer retention
    condition = (
      var.environment == "prod" ? var.backup_retention >= 7 : true
    )
    error_message = "Production environment requires backup_retention >= 7 days"
  }
}
```

### Write-Only Arguments (Terraform 1.11+)

**Use write-only arguments or external secret management for every secret.**

Read the secret through an `ephemeral` resource rather than a `data` source:
Terraform writes data-source results to state, and `password_wo` protects only
the resource attribute.

This path requires Terraform 1.11+ and AWS provider 5.88.0+ (where
`aws_db_instance.password_wo` landed). Check the pins in `versions.tf` first;
below those floors, use `manage_master_user_password` instead (see Secrets
Management in the Security & Compliance reference listed in SKILL.md).

```hcl
# GOOD - External secret, ephemeral lookup, write-only argument
ephemeral "aws_secretsmanager_secret_version" "db_password" {
  secret_id = "prod-database-password"
}

resource "aws_db_instance" "this" {
  engine         = "mysql"
  instance_class = "db.t3.micro"
  username       = "admin"

  # write-only: Terraform sends to AWS then forgets it (not in state).
  # password_wo_version is required alongside password_wo; bump it to rotate.
  password_wo         = ephemeral.aws_secretsmanager_secret_version.db_password.secret_string
  password_wo_version = 1
}

# BAD - Data source puts the secret in state before password_wo sees it
data "aws_secretsmanager_secret_version" "db_password" {
  secret_id = "prod-database-password"
}

resource "aws_db_instance" "this" {
  password_wo         = data.aws_secretsmanager_secret_version.db_password.secret_string
  password_wo_version = 1
}

# BAD - Secret ends up in state file
resource "random_password" "db" {
  length = 16
}

resource "aws_db_instance" "this" {
  password = random_password.db.result  # Stored in state!
}

# BAD - Variable secret stored in state
resource "aws_db_instance" "this" {
  password = var.db_password  # Ends up in state file
}
```

---

## Version Management

> **Provectus Convention: All versions must be pinned to exact versions. No pessimistic (`~>`) or range constraints.**

### Version Constraint Syntax

```hcl
# Exact version (required by Provectus convention)
version = "= 6.41.0"

# For modules (quotes-only syntax also pins exactly)
version = "5.1.2"
```

### Versioning Strategy by Component

**Terraform itself:**
```hcl
# versions.tf
terraform {
  # Minimum version. The exact version is in .terraform-version.
  required_version = ">= X.Y.Z"
}
```

```text
# .terraform-version (read by tfenv; CI uses the same version)
X.Y.Z
```

An exact `required_version` stops Dependabot: it runs a newer Terraform, `terraform init` fails in a root that calls modules, and the root drops out of the update PR.

**Providers:**
```hcl
# versions.tf
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.41.0"  # Pin exact version
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.6.3"
    }
  }
}
```

**Modules:**
```hcl
# All environments - pin exact version
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "5.1.2"  # Exact version for all environments
}
```

### Update Strategy

**Security patches:**
- Update immediately
- Test in dev -> stage -> prod
- Prioritize provider and Terraform core updates

**Minor versions:**
- Regular maintenance windows (monthly/quarterly)
- Review changelog for breaking changes
- Test thoroughly before production

**Major versions:**
- Planned upgrade cycles
- Dedicated testing period
- May require code changes
- Update in phases: dev -> stage -> prod

### Version Management Workflow

```hcl
# Step 1: Lock versions in versions.tf (Terraform itself: exact in .terraform-version)
terraform {
  required_version = ">= X.Y.Z"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.41.0"
    }
  }
}

# Step 2: Generate lock file (commit this)
terraform init
# Creates .terraform.lock.hcl with exact versions used

# Step 3: When updating, change the exact version in versions.tf first
# Then run terraform init -upgrade and commit the updated lock file
# (multi-OS teams/CI: terraform providers lock -platform=linux_amd64 -platform=darwin_arm64)

# Step 4: Review and test changes before committing
terraform plan
```

### Example versions.tf Template

```hcl
terraform {
  # Terraform version - minimum here, exact in .terraform-version
  required_version = ">= X.Y.Z"

  # Provider versions - pinned exactly
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.41.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "= 3.6.3"
    }
    null = {
      source  = "hashicorp/null"
      version = "= 3.2.3"
    }
  }

  # Backend configuration (optional here, often in backend.tf)
  backend "s3" {
    bucket = "my-terraform-state"
    key          = "infrastructure/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true # S3 native state locking (Terraform >= 1.10)
  }
}
```

---

## Refactoring Patterns

### Terraform Version Upgrades

#### 0.12/0.13 -> 1.x Migration Checklist

**Replace legacy patterns with modern equivalents:**

- [ ] Replace `element(concat(...))` with `try()`
- [ ] Add `nullable = false` to variables that shouldn't accept null
- [ ] Use `optional()` in object types for optional attributes
- [ ] Add `validation` blocks to variables with constraints
- [ ] Migrate secrets to write-only arguments (Terraform 1.11+)
- [ ] Use `moved` blocks for resource refactoring (Terraform 1.1+)
- [ ] Consider cross-variable validation (Terraform 1.9+)

**Example migration:**

```hcl
# Before (0.12 style)
output "security_group_id" {
  value = element(concat(aws_security_group.this.*.id, [""]), 0)
}

variable "config" {
  type = object({
    name = string
    size = number
  })
}

# After (1.x style)
output "security_group_id" {
  description = "The ID of the security group"
  value       = try(aws_security_group.this[0].id, "")
}

variable "config" {
  description = "Configuration settings"
  type = object({
    name = string
    size = optional(number, 100)  # Optional with default
  })
  nullable = false  # Don't accept null
}
```

### Secrets Remediation

**Pattern:** Move secrets out of Terraform state into external secret management.

#### Before - Secrets in State

```hcl
# BAD - Secret generated and stored in state
resource "random_password" "db" {
  length  = 16
  special = true
}

resource "aws_db_instance" "this" {
  engine   = "mysql"
  username = "admin"
  password = random_password.db.result  # In state!
}

# OR

# BAD - Secret passed via variable and stored in state
variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true  # Marked sensitive but still in state!
}

resource "aws_db_instance" "this" {
  password = var.db_password  # In state!
}
```

#### After - External Secret Management

**Option 1: Write-only arguments (Terraform 1.11+)**

```hcl
# GOOD - Ephemeral fetch from AWS Secrets Manager (never lands in state)
ephemeral "aws_secretsmanager_secret_version" "db_password" {
  secret_id = "prod-database-password"
}

resource "aws_db_instance" "this" {
  engine         = "mysql"
  instance_class = "db.t3.micro"
  username       = "admin"

  # write-only: Sent to AWS, not stored in state.
  # password_wo_version is required alongside password_wo; bump it to rotate.
  password_wo         = ephemeral.aws_secretsmanager_secret_version.db_password.secret_string
  password_wo_version = 1
}
```

**Option 2: Let RDS own the password (if Terraform 1.11+ not available)**

```hcl
# GOOD - AWS generates the password, stores it in Secrets Manager,
# and Terraform never sees the value
resource "aws_db_instance" "this" {
  engine         = "mysql"
  instance_class = "db.t3.micro"
  username       = "admin"

  manage_master_user_password = true # Cannot be combined with password/password_wo
}
```

Read the generated secret from `aws_db_instance.this.master_user_secret` when
an application needs its ARN. This is not a way to keep using a pre-existing
secret: RDS creates its own and ignores any other, so existing consumers have
to be repointed.

**Migration steps** (require Terraform 1.11+ and AWS provider 5.88.0+;
otherwise use `manage_master_user_password` above):

1. Create secret in AWS Secrets Manager (outside Terraform)
2. Read the secret with an `ephemeral` lookup (not a `data` source)
3. Pass it to the write-only argument (`password_wo` + `password_wo_version`) —
   Terraform accepts an ephemeral value only in a write-only argument
4. Remove `random_password` resource or variable
5. Run `terraform apply` to update
6. Verify secret not in state: `terraform show` should not display password

---

## Locals for Dependency Management

**Use locals to hint explicit resource deletion order:**

```hcl
# GOOD - Forces correct deletion order
# Ensures subnets deleted before secondary CIDR blocks

locals {
  # References secondary CIDR first, falling back to VPC
  # This forces Terraform to delete subnets before CIDR association
  vpc_id = try(
    aws_vpc_ipv4_cidr_block_association.this[0].vpc_id,
    aws_vpc.this.id,
    ""
  )
}

resource "aws_vpc" "this" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_vpc_ipv4_cidr_block_association" "this" {
  count = var.add_secondary_cidr ? 1 : 0

  vpc_id     = aws_vpc.this.id
  cidr_block = "10.1.0.0/16"
}

resource "aws_subnet" "public" {
  # Uses local instead of direct reference
  # Creates implicit dependency on CIDR association
  vpc_id     = local.vpc_id
  cidr_block = "10.1.0.0/24"
}

# Without local: Terraform might try to delete CIDR before subnets -> ERROR
# With local: Subnets deleted first, then CIDR association, then VPC
```

**Why this matters:**
- Prevents deletion errors when destroying infrastructure
- Ensures correct dependency order without explicit `depends_on`
- Particularly useful for complex VPC configurations with secondary CIDR blocks

**Common use cases:**
- VPC with secondary CIDR blocks
- Resources that depend on optional configurations
- Complex deletion order requirements

---

**Back to:** [Main Skill File](../SKILL.md)
