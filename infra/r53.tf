# Manage domain names and ACM certificates, if applicable
# A certificate is required for any HTTPS ALB listener; given validation time, certificates
# are best managed in the Console, away from terraform destroy/apply cycles.

data "aws_acm_certificate" "budibase_alb" {
  domain      = "${var.PREFIX}${var.ALB_SUBDOMAIN_SUFFIX}.${var.ALB_DOMAIN_NAME}"
  types       = ["AMAZON_ISSUED"]
  most_recent = true
}

# Route53 alias record creation assumes the pre-existence of a Route53 hosted zone

data "aws_route53_zone" "budibase_domain" {
  name = var.ALB_DOMAIN_NAME
}

resource "aws_route53_record" "budibase_subdomain" {
  zone_id = data.aws_route53_zone.budibase_domain.zone_id
  name    = "${var.PREFIX}${var.ALB_SUBDOMAIN_SUFFIX}.${var.ALB_DOMAIN_NAME}"
  type    = "A"

  alias {
    name    = aws_lb.budibase_alb.dns_name
    zone_id = aws_lb.budibase_alb.zone_id

    evaluate_target_health = true
  }
}
