# Quick Reference

> **Part of:** [terraform-skill](../SKILL.md)
> **Purpose:** Command cheat sheets and decision flowcharts

This document provides quick lookup tables, command references, and decision flowcharts for rapid consultation during development.

---

## Table of Contents

1. [Command Cheat Sheet](#command-cheat-sheet)
2. [Decision Flowchart](#decision-flowchart)
3. [Version-Specific Guidance](#version-specific-guidance)
4. [Troubleshooting Guide](#troubleshooting-guide)
5. [Migration Paths](#migration-paths)
6. [Pre-Commit Checklist](#pre-commit-checklist)
7. [Version Management Quick Reference](#version-management-quick-reference)
8. [Refactoring Quick Reference](#refactoring-quick-reference)
9. [Common Patterns](#common-patterns)

---

## Command Cheat Sheet

### Static Analysis

Works with both `terraform` and `tofu` commands:

```bash
# Format and validate
terraform fmt -recursive -check    # or: tofu fmt -recursive -check
terraform validate                 # or: tofu validate

# Linting
tflint --init && tflint

# Security scanning
checkov -d .
```

### Native Tests (1.6+)

```bash
# Run all tests
terraform test                     # or: tofu test

# Run tests in specific directory
terraform test -test-directory=tests/unit/

# Verbose output
terraform test -verbose
```

### Plan Validation

```bash
# Generate and review plan
terraform plan -out tfplan         # or: tofu plan -out tfplan

# Convert plan to pretty JSON
terraform show -json tfplan | jq -r '.' > tfplan.json

# Check for specific changes
terraform show tfplan | grep "will be created"
```

---

## Decision Flowchart

### Testing Approach Selection

```
Need to test Terraform/OpenTofu code?
│
├─ Just syntax/format?
│  └─ terraform/tofu validate + fmt
│
├─ Static security scan?
│  └─ trivy + checkov
│
├─ Terraform/OpenTofu 1.6+?
│  ├─ Simple logic test?
│  │  └─ Native terraform/tofu test
│  │
│  └─ Complex integration?
│     └─ Terratest
│
└─ Pre-1.6?
   ├─ Go team?
   │  └─ Terratest
   │
   └─ Neither?
      └─ Plan to upgrade Terraform/OpenTofu
```

### Module Development Workflow

```
1. Plan
   ├─ Define inputs (variables.tf)
   ├─ Define outputs (outputs.tf)
   └─ Document purpose (README.md)

2. Implement
   ├─ Create resources (main.tf)
   ├─ Pin versions (versions.tf)
   └─ Add examples (examples/simple, examples/complete)

3. Test
   ├─ Static analysis (validate, fmt, lint)
   ├─ Unit tests (native or Terratest)
   └─ Integration tests (examples/)

4. Document
   ├─ Update README with usage
   ├─ Document inputs/outputs
   └─ Add CHANGELOG

5. Publish
   ├─ Tag version (git tag v1.0.0)
   ├─ Push to registry
   └─ Announce changes
```

---

## Version-Specific Guidance

### Terraform 1.0-1.5

- No native testing framework
- Use Terratest
- Focus on static analysis
- terraform plan validation

### Terraform 1.6+ / OpenTofu 1.6+

- Native `terraform test` / `tofu test` available
- Consider migrating simple tests from Terratest
- Keep Terratest for complex integration
- All Terraform 1.0+ features available

### Terraform 1.7+ / OpenTofu 1.7+

- Mock providers available for unit testing
- Reduce costs with mocking
- Use real integration tests for final validation
- Faster test iteration

### Terraform vs OpenTofu Comparison

This skill targets Terraform. OpenTofu is largely compatible, but verify feature floors under it before relying on anything listed as 1.6+ or newer. The choice depends on your requirements:

**Quick Decision Matrix:**

| Factor | Terraform | OpenTofu |
|--------|-----------|----------|
| **Licensing** | Business Source License (BSL) 1.1 | Mozilla Public License 2.0 (MPL 2.0) |
| **Governance** | HashiCorp (single vendor) | Linux Foundation (community-driven) |
| **Native Testing** | 1.6+ | 1.6+ |
| **Mock Providers** | 1.7+ | 1.7+ |
| **Feature Parity** | Reference implementation | Compatible fork with some additions |
| **Enterprise Support** | HCP Terraform, Terraform Cloud | Multiple vendors |
| **Migration Path** | N/A | Compatible with Terraform <=1.5; diverged since 1.6 |

**When to choose Terraform:**
- Using HashiCorp Terraform Cloud or HCP Terraform
- Enterprise support contract with HashiCorp
- Need absolute latest features first

**When to choose OpenTofu:**
- Prefer open-source governance model
- Want to avoid vendor lock-in concerns
- Building on community-driven development
- BSL 1.1 license doesn't fit your use case

**For this skill:**
- Commands are shown for both: `terraform` and `tofu`
- Most patterns work identically, though differences exist (see release notes)
- Version-specific features noted (1.6+, 1.7+, etc.)
- **Note:** Since 1.6 the platforms have diverged; features this skill relies on, such as `ephemeral` resources and write-only arguments, need their own version check under OpenTofu

When creating modules, the binary is detected from the commands the repo actually runs (CI config, README, Makefile) and from OpenTofu-only markers such as `*.tofu` files or a `registry.opentofu.org` host in `.terraform.lock.hcl` — the mere presence of that lock file is not evidence, since both tools write it. Detection defaults to Terraform; specify a preference to override it.

---

## Troubleshooting Guide

### Issue: Tests fail in CI but pass locally

**Symptoms:**
- Tests pass on your machine
- Same tests fail in GitHub Actions/GitLab CI

**Common Causes:**
1. Different Terraform/provider versions
2. Different environment variables
3. Different AWS credentials/permissions

**Solution:**

```hcl
# versions.tf - Pin versions exactly (Provectus convention)
terraform {
  required_version = ">= X.Y.Z"  # exact version in .terraform-version

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "= 6.41.0"  # Pin exact version
    }
  }
}
```

### Issue: Parallel tests conflict

**Symptoms:**
- Tests fail when run in parallel
- Error: "ResourceAlreadyExistsException"

**Cause:** Resource naming collisions

**Solution:**

```go
// Use unique identifiers
import "github.com/gruntwork-io/terratest/modules/random"

uniqueId := random.UniqueId()
bucketName := fmt.Sprintf("test-bucket-%s", uniqueId)
```

### Issue: High test costs

**Symptoms:**
- AWS bill increasing from tests
- Many orphaned resources in test account

**Solutions:**

1. **Use mocking for unit tests** (Terraform 1.7+)
   ```hcl
   mock_provider "aws" { ... }
   ```

2. **Implement resource TTL tags**
   ```go
   Vars: map[string]interface{}{
       "tags": map[string]string{
           "Environment": "test",
           "TTL":         "2h",
       },
   }
   ```

3. **Run integration tests only on main branch**
   ```yaml
   if: github.ref == 'refs/heads/main'
   ```

4. **Use smaller instance types**
   ```hcl
   instance_type = "t3.micro"  # Not "m5.large"
   ```

5. **Share test resources when safe**
   - VPCs, security groups (rarely change)
   - Don't share: instances, databases (change often)

---

## Migration Paths

### From Manual Testing -> Automated

**Phase 1:** Static analysis
```bash
terraform validate
terraform fmt -check
```

**Phase 2:** Plan review
```bash
terraform plan -out=tfplan
# Manual review
```

**Phase 3:** Automated tests
- Native tests (1.6+)
- OR Terratest

**Phase 4:** CI/CD integration
- GitHub Actions / GitLab CI
- Automated apply on main branch

### From Terratest -> Native Tests (1.6+)

**Strategy:** Gradual migration

1. **Keep Terratest for:**
   - Complex integration tests
   - Multi-step workflows
   - Cross-provider tests

2. **Migrate to native tests:**
   - Simple unit tests
   - Logic validation
   - Mock-friendly tests

3. **During transition:**
   - Maintain both frameworks
   - Gradually increase native test coverage
   - Remove Terratest tests once replaced

**Example:** Mixed approach

```
tests/
├── unit/                    # Native tests
│   └── validation.tftest.hcl
└── integration/             # Terratest
    └── complete_test.go
```

### From Terraform -> OpenTofu

Terraform and OpenTofu have diverged since 1.6, so check the OpenTofu release notes for every feature this skill relies on (notably `ephemeral` resources and write-only arguments) before switching; the version floors in this skill are Terraform's.

1. **Check feature floors** against the OpenTofu release notes for your target version

2. **Update CI/CD:**
   ```bash
   # Replace
   terraform init
   terraform plan
   terraform apply

   # With
   tofu init
   tofu plan
   tofu apply
   ```

3. **Update documentation:**
   - README mentions OpenTofu compatibility
   - CI/CD workflows use `tofu` command

---

## Pre-Commit Checklist

### Formatting & Validation

Run these commands before every commit:

```bash
# Format all Terraform files
terraform fmt -recursive

# Validate configuration
terraform validate
```

### Naming Convention Review

- [ ] All identifiers use `_` not `-`
- [ ] No resource names repeat resource type (no `aws_vpc.main_vpc`)
- [ ] Single-instance resources named `this` or descriptive name
- [ ] Variables have plural names for lists/maps (`subnet_ids` not `subnet_id`)
- [ ] All variables have descriptions
- [ ] All outputs have descriptions
- [ ] Output names follow `{name}_{type}_{attribute}` pattern
- [ ] No double negatives in variable names

### Code Structure Review

- [ ] `count`/`for_each` at top of resource blocks (blank line after)
- [ ] `tags` as last real argument in resources
- [ ] `depends_on` after tags (if used)
- [ ] `lifecycle` at end of resource (if used)
- [ ] Variables ordered: description -> type -> default -> sensitive -> nullable -> validation
- [ ] Only `#` comments used (no `//` or `/* */`)

### Modern Features Check

- [ ] Using `try()` not `element(concat())`
- [ ] Secrets reach resources through write-only arguments fed by `ephemeral` lookups, never `data` sources (data-source results are stored in state)
- [ ] `nullable = false` set on non-null variables
- [ ] `optional()` used in object types where applicable (Terraform 1.3+)
- [ ] Variable validation blocks added where constraints needed
- [ ] Consider cross-variable validation for related variables (Terraform 1.9+)

### Architecture Review

- [ ] Root modules use `locals.tf` instead of `terraform.tfvars` (Provectus convention)
- [ ] Remote state configured (never local state)
- [ ] Resource modules don't hardcode values (use variables/data sources)
- [ ] Values between roots read via data-source lookups by name/tag, not `terraform_remote_state` (Provectus convention)
- [ ] Registry modules used for components they cover; every module `version` is exact
- [ ] One root per environment, split into layer files (`network.tf`, `dns.tf`, `data.tf`, `app.tf`); stateful resources have deletion protection
- [ ] File structure follows standard: main.tf, variables.tf, outputs.tf, versions.tf
- [ ] All taggable resources include required tags: `Environment`, `Project`, `Owner`, `ManagedBy`
- [ ] Tags defined via `local.required_tags` and merged per-resource

### Documentation Check

Required documentation for all modules:

- [ ] **README.md exists** with absolute links (Terraform Registry compatibility)
- [ ] **All variables documented** in README with descriptions and types
- [ ] **All outputs documented** in README with descriptions
- [ ] **Usage examples provided** showing how to use the module
- [ ] **Version requirements specified** (Terraform version, provider versions)

---

## Version Management Quick Reference

> **Provectus Convention: All versions must be pinned to exact versions.**

### Constraint Syntax

| Syntax | Meaning | Provectus Policy |
|--------|---------|-----------------|
| `"= 6.41.0"` | Exact version | **Required** |
| `"5.1.2"` | Exact version (modules) | **Required** |

### Strategy by Component

| Component | Recommendation | Example |
|-----------|----------------|---------|
| **Terraform** | Exact version in `.terraform-version`, minimum in code | `required_version = ">= X.Y.Z"` |
| **Providers** | Pin exact version | `version = "= 6.41.0"` |
| **Modules (prod)** | Pin exact version | `version = "5.1.2"` |
| **Modules (dev)** | Pin exact version | `version = "5.1.2"` |

### Update Workflow

```bash
# Step 1: Lock versions initially
terraform init              # Creates .terraform.lock.hcl

# Step 2: When updating, change the exact version in versions.tf first
# Then run terraform init -upgrade

# Step 3: Review changes
terraform plan

# Step 4: Commit lock file
git add .terraform.lock.hcl
git commit -m "Update provider versions"
```

### Update Strategy

**Security patches:**
- Update immediately
- Test: dev -> stage -> prod
- Prioritize Terraform core and provider updates

**Minor versions:**
- Regular maintenance (monthly/quarterly)
- Review changelog for breaking changes
- Test thoroughly before production

**Major versions:**
- Planned upgrade cycles
- Dedicated testing period
- May require code changes
- Phased rollout: dev -> stage -> prod

---

## Refactoring Quick Reference

### Common Refactoring Patterns

#### Pattern 1: Count to For_Each Migration

**When:** Need stable resource addressing or items might be reordered

```bash
# Step 1: Add for_each, keep count commented
# Step 2: Add moved blocks for each resource
# Step 3: Run terraform plan (should show "moved" not "destroy/create")
# Step 4: Apply changes
# Step 5: Remove commented count
```

**Key principle:** Use `moved` blocks to preserve existing resources

#### Pattern 2: Legacy to Modern Terraform

**0.12/0.13 -> 1.x checklist:**

- [ ] Replace `element(concat(...))` -> `try()`
- [ ] Add `nullable = false` where appropriate
- [ ] Use `optional()` in object types (1.3+)
- [ ] Add `validation` blocks
- [ ] Migrate secrets to write-only arguments (1.11+)
- [ ] Use `moved` blocks for refactoring (1.1+)
- [ ] Add cross-variable validation (1.9+)

#### Pattern 3: Secrets Remediation

**Goal:** Move secrets out of Terraform state

```bash
# Requires Terraform 1.11+ and AWS provider 5.88.0+;
# otherwise use manage_master_user_password instead.
# Step 1: Create secret in AWS Secrets Manager (outside Terraform)
aws secretsmanager create-secret --name prod-db-password --secret-string "..."

# Step 2: Read it with an ephemeral lookup, not a data source (data is state)
# Step 3: Pass it to the write-only argument (password_wo); an ephemeral
#         value is accepted only there
# Step 4: Remove random_password resource or variable
# Step 5: Apply and verify secret not in state
terraform show | grep -i password  # Should not appear
```

### Refactoring Decision Tree

```
What are you refactoring?

├─ Resource addressing (count[0] -> for_each["key"])
│  └─ Use: moved blocks + for_each conversion
│
├─ Secrets in state
│  └─ Use: AWS Secrets Manager + write-only arguments (1.11+)
│
├─ Legacy Terraform syntax (0.12/0.13)
│  └─ Use: Modern feature checklist above
│
└─ Module structure (rename, reorganize)
   └─ Use: moved blocks to preserve resources
```

### Migration Best Practices

**Before refactoring:**
1. Backup state file
2. Test in development first
3. Review terraform plan carefully
4. Document what changed and why

**During refactoring:**
1. One change at a time
2. Verify each step with terraform plan
3. Use moved blocks, not destroy/recreate
4. Keep git history clean with logical commits

**After refactoring:**
1. Verify idempotency (plan shows no changes)
2. Test in staging before production
3. Update documentation
4. Communicate changes to team

For detailed refactoring patterns, see the Refactoring Patterns section of the Code Patterns reference listed in SKILL.md.

---

## Common Patterns

### Resource Naming

```hcl
# Good: Descriptive, contextual
resource "aws_instance" "web_server" { }
resource "aws_s3_bucket" "application_logs" { }

# Bad: Generic
resource "aws_instance" "main" { }
resource "aws_s3_bucket" "bucket" { }
```

### Variable Naming

```hcl
# Good: Context-specific
var.vpc_cidr_block
var.database_instance_class

# Bad: Generic
var.cidr
var.instance_class
```

### File Organization

```
Standard module structure:
├── main.tf          # Primary resources
├── variables.tf     # Input variables
├── outputs.tf       # Output values
├── versions.tf      # Provider versions
└── README.md        # Documentation
```

---

**Back to:** [Main Skill File](../SKILL.md)
