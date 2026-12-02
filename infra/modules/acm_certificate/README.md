# acm_certificate

<!-- BEGIN_TF_DOCS -->
## Resources

| Name | Type |
|------|------|
| `aws_acm_certificate.this` | resource |
| `aws_acm_certificate_validation.this` | resource |
| `aws_route53_record.this` | resource |
| `aws_route53_zone.this` | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_await_validation"></a> [await\_validation](#input\_await\_validation) | Either to wait until AWS ACM certificate is moved to `Issued` state. | `bool` | `false` | no |
| <a name="input_config"></a> [config](#input\_config) | Certificate request details. | <pre>object({<br/>    domain_name               = string<br/>    subject_alternative_names = list(string)<br/>    private_zone              = bool<br/>  })</pre> | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags to apply to the certificate. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_certificate_arn"></a> [certificate\_arn](#output\_certificate\_arn) | ARN of the ACM certificate |
<!-- END_TF_DOCS -->
