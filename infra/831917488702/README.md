# infra

<!-- BEGIN_TF_DOCS -->
## Modules

| Name | Source |
|------|--------|
| acm_certificates | ../modules/acm_certificate |
| alb_sg | ../modules/security_groups |
| ecs | ../modules/ecs |
| ecs_execution_role | ../modules/iam_role |
| ecs_sg | ../modules/security_groups |
| ecs_task_role | ../modules/iam_role |
| network | ../modules/vpc |

## Resources

| Name | Type |
|------|------|
| `aws_ecr_lifecycle_policy.mcp` | resource |
| `aws_ecr_repository.mcp` | resource |
| `aws_iam_role.github_deploy` | resource |
| `aws_iam_role_policy.github_deploy` | resource |
| `aws_lb.main` | resource |
| `aws_lb_listener.http` | resource |
| `aws_lb_listener.https` | resource |
| `aws_lb_target_group.mcp` | resource |
| `aws_route53_record.app` | resource |
| `aws_route53_zone.subdomain` | resource |
| `aws_ssm_parameter.embedding_model` | resource |
| `aws_ssm_parameter.host` | resource |
| `aws_ssm_parameter.port` | resource |
| `aws_ssm_parameter.posthog_api_key` | resource |
| `aws_ssm_parameter.registry_path` | resource |
| `aws_ssm_parameter.search_threshold` | resource |
| `aws_ssm_parameter.version` | resource |
| `aws_caller_identity.current` | data source |
| `aws_iam_openid_connect_provider.github` | data source |
| `aws_iam_policy_document.ecs_assume_role` | data source |
| `aws_iam_policy_document.github_deploy` | data source |
| `aws_iam_policy_document.github_deploy_assume` | data source |
| `aws_iam_policy_document.ssm_read` | data source |
| `aws_partition.current` | data source |

## Inputs

No inputs.

## Outputs

No outputs.
<!-- END_TF_DOCS -->
