data "aws_caller_identity" "current" {}

# ============================================================
# OCI — k3s compute instance (Oracle A1 ARM64)
# ============================================================
resource "oci_core_vcn" "k3s" {
  cidr_block     = "10.0.0.0/16"
  display_name   = "cicd-platform-k3s-vcn"
  compartment_id = var.oci_compartment_ocid
}

resource "oci_core_subnet" "k3s" {
  vcn_id         = oci_core_vcn.k3s.id
  cidr_block     = "10.0.1.0/24"
  display_name   = "cicd-platform-k3s-subnet"
  compartment_id = var.oci_compartment_ocid
}

resource "oci_core_internet_gateway" "k3s" {
  compartment_id = var.oci_compartment_ocid
  vcn_id         = oci_core_vcn.k3s.id
  display_name   = "cicd-platform-k3s-igw"
}

resource "oci_core_route_table" "k3s" {
  compartment_id = var.oci_compartment_ocid
  vcn_id         = oci_core_vcn.k3s.id
  display_name   = "cicd-platform-k3s-route-table"
  route_rules {
    network_entity_id = oci_core_internet_gateway.k3s.id
    destination       = "0.0.0.0/0"
  }
}

resource "oci_core_security_list" "k3s" {
  compartment_id = var.oci_compartment_ocid
  vcn_id         = oci_core_vcn.k3s.id
  display_name   = "cicd-platform-k3s-security-list"
  ingress_security_rules {
    protocol   = "6"
    source     = "0.0.0.0/0"
    tcp_options { min = 22; max = 22 }   # SSH
    description = "SSH"
  }
  ingress_security_rules {
    protocol   = "6"
    source     = "0.0.0.0/0"
    tcp_options { min = 80; max = 80 }   # HTTP
    description = "HTTP"
  }
  ingress_security_rules {
    protocol   = "6"
    source     = "0.0.0.0/0"
    tcp_options { min = 443; max = 443 } # HTTPS
    description = "HTTPS"
  }
  ingress_security_rules {
    protocol   = "6"
    source     = "0.0.0.0/0"
    tcp_options { min = 6443; max = 6443 } # k3s API
    description = "k3s API"
  }
  egress_security_rules {
    protocol   = "all"
    destination = "0.0.0.0/0"
    description = "All outbound"
  }
}

resource "oci_core_instance" "k3s" {
  compartment_id = var.oci_compartment_ocid
  display_name   = "cicd-platform-k3s-node"
  shape          = var.oci_instance_shape
  source_details {
    source_id   = var.oci_boot_image_ocid
    source_type = "image"
  }
  subnet_id = oci_core_subnet.k3s.id
  metadata = {
    ssh_authorized_keys = var.oci_ssh_public_key
  }
  shape_config {
    ocpus = 2
    memory_in_gbs = 12  # Oracle A1 always-free: up to 4 OCPUs, 24 GB RAM
  }
}

# ---------- GitHub Actions OIDC (no long-lived AWS keys) ----------
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "gha_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:ref:refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "gha" {
  name               = "cicd-platform-github-actions"
  assume_role_policy = data.aws_iam_policy_document.gha_assume.json
}

data "aws_iam_policy_document" "gha_permissions" {
  statement {
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
  }
}

resource "aws_iam_role_policy" "gha" {
  role   = aws_iam_role.gha.id
  policy = data.aws_iam_policy_document.gha_permissions.json
}

# ---------- Alerts: SNS -> Lambda -> Discord ----------
resource "aws_sns_topic" "alerts" {
  name = "cicd-platform-alerts"
}

data "aws_iam_policy_document" "sns_publish" {
  statement {
    actions   = ["sns:Publish"]
    resources = [aws_sns_topic.alerts.arn]
    principals {
      type        = "Service"
      identifiers = ["budgets.amazonaws.com"]
    }
  }
}

resource "aws_sns_topic_policy" "alerts" {
  arn    = aws_sns_topic.alerts.arn
  policy = data.aws_iam_policy_document.sns_publish.json
}

data "archive_file" "notify" {
  type        = "zip"
  source_file = "${path.module}/lambda/handler.py"
  output_path = "${path.module}/lambda/notify.zip"
}

resource "aws_cloudwatch_log_group" "notify" {
  name              = "/aws/lambda/cicd-platform-notify"
  retention_in_days = 7
}

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "notify" {
  name               = "cicd-platform-notify-lambda"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

data "aws_iam_policy_document" "notify" {
  statement {
    actions   = ["ssm:GetParameter"]
    resources = ["arn:aws:ssm:${var.region}:${data.aws_caller_identity.current.account_id}:parameter${var.webhook_param_name}"]
  }
  statement {
    actions   = ["logs:CreateLogStream", "logs:PutLogEvents"]
    resources = ["${aws_cloudwatch_log_group.notify.arn}:*"]
  }
}

resource "aws_iam_role_policy" "notify" {
  role   = aws_iam_role.notify.id
  policy = data.aws_iam_policy_document.notify.json
}

resource "aws_lambda_function" "notify" {
  function_name    = "cicd-platform-notify"
  role             = aws_iam_role.notify.arn
  runtime          = "python3.12"
  handler          = "handler.handler"
  filename         = data.archive_file.notify.output_path
  source_code_hash = data.archive_file.notify.output_base64sha256
  timeout          = 15
  memory_size      = 128
  environment {
    variables = { WEBHOOK_PARAM = var.webhook_param_name }
  }
  depends_on = [aws_cloudwatch_log_group.notify]
}

resource "aws_lambda_permission" "sns" {
  statement_id  = "AllowSNS"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notify.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alerts.arn
}

resource "aws_sns_topic_subscription" "lambda" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.notify.arn
}

# ---------- Cost guard ----------
resource "aws_budgets_budget" "monthly" {
  name         = "cicd-platform-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.monthly_budget_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
    subscriber_sns_topic_arns  = [aws_sns_topic.alerts.arn]
  }
}
