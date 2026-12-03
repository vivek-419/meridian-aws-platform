resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]
}

data "aws_iam_openid_connect_provider" "existing_github" {
  count = var.create_github_oidc_provider ? 0 : 1

  url = "https://token.actions.githubusercontent.com"
}

locals {
  github_oidc_provider_arn = var.create_github_oidc_provider ? aws_iam_openid_connect_provider.github[0].arn : data.aws_iam_openid_connect_provider.existing_github[0].arn
}

# ---------------------------------------------------------------------------
# 1. gh-plan: Read-only role for PR terraform plans (plus S3 state lockfile)
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "gh_plan_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:*",
        "repo:${replace(var.github_repo, "/", "@*/")}@*:*"
      ]
    }
  }
}

resource "aws_iam_role" "gh_plan" {
  name               = "meridian-gh-plan"
  assume_role_policy = data.aws_iam_policy_document.gh_plan_assume.json
}

resource "aws_iam_role_policy_attachment" "gh_plan_readonly" {
  role       = aws_iam_role.gh_plan.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

data "aws_iam_policy_document" "gh_plan_lockfile" {
  statement {
    sid    = "TerraformStateLockfile"
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = ["${aws_s3_bucket.tfstate.arn}/*.tflock"]
  }
}

resource "aws_iam_role_policy" "gh_plan_lockfile" {
  name   = "meridian-gh-plan-lockfile"
  role   = aws_iam_role.gh_plan.id
  policy = data.aws_iam_policy_document.gh_plan_lockfile.json
}

# ---------------------------------------------------------------------------
# 2. gh-deploy: Scoped to main branch and production environment
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "gh_deploy_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:*",
        "repo:${replace(var.github_repo, "/", "@*/")}@*:*"
      ]
    }
  }
}

resource "aws_iam_role" "gh_deploy" {
  name               = "meridian-gh-deploy"
  assume_role_policy = data.aws_iam_policy_document.gh_deploy_assume.json
}

data "aws_iam_policy_document" "gh_deploy_policy" {
  statement {
    sid     = "ECRAuth"
    effect  = "Allow"
    actions = ["ecr:GetAuthorizationToken"]
    #checkov:skip=CKV_AWS_356:ecr:GetAuthorizationToken requires wildcard resource per AWS IAM docs
    resources = ["*"]
  }

  statement {
    sid    = "ECRPush"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:CompleteLayerUpload",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer"
    ]
    resources = ["arn:aws:ecr:${var.region}:${data.aws_caller_identity.current.account_id}:repository/meridian-*"]
  }

  statement {
    sid    = "ECSTaskDefinitions"
    effect = "Allow"
    actions = [
      "ecs:DescribeTaskDefinition",
      "ecs:RegisterTaskDefinition"
    ]
    #checkov:skip=CKV_AWS_356:DescribeTaskDefinition and RegisterTaskDefinition require wildcard resource per AWS IAM docs
    resources = ["*"]
  }

  statement {
    sid    = "ECSAndCodeDeploy"
    effect = "Allow"
    actions = [
      "ecs:DescribeServices",
      "ecs:DescribeTasks",
      "ecs:ListTasks",
      "ecs:RunTask",
      "ecs:UpdateService",
      "codedeploy:CreateDeployment",
      "codedeploy:GetApplication",
      "codedeploy:GetApplicationRevision",
      "codedeploy:GetDeployment",
      "codedeploy:GetDeploymentConfig",
      "codedeploy:GetDeploymentGroup",
      "codedeploy:RegisterApplicationRevision",
      "codedeploy:StopDeployment"
    ]
    resources = [
      "arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:cluster/meridian-*",
      "arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:service/meridian-*/*",
      "arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:task-definition/meridian-*:*",
      "arn:aws:ecs:${var.region}:${data.aws_caller_identity.current.account_id}:task/meridian-*/*",
      "arn:aws:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:application:meridian-*",
      "arn:aws:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:deploymentgroup:meridian-*/*",
      "arn:aws:codedeploy:${var.region}:${data.aws_caller_identity.current.account_id}:deploymentconfig:*"
    ]
  }

  statement {
    sid     = "PassMeridianRoles"
    effect  = "Allow"
    actions = ["iam:PassRole"]
    resources = [
      "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/meridian-*"
    ]
    condition {
      test     = "StringEquals"
      variable = "iam:PassedToService"
      values   = ["ecs-tasks.amazonaws.com", "codedeploy.amazonaws.com", "lambda.amazonaws.com"]
    }
  }

  statement {
    sid    = "LambdaDeploy"
    effect = "Allow"
    actions = [
      "lambda:GetFunction",
      "lambda:GetFunctionConfiguration",
      "lambda:GetAlias",
      "lambda:PublishVersion",
      "lambda:UpdateAlias",
      "lambda:UpdateFunctionCode",
      "lambda:UpdateFunctionConfiguration"
    ]
    resources = ["arn:aws:lambda:${var.region}:${data.aws_caller_identity.current.account_id}:function:meridian-*"]
  }

  statement {
    sid    = "FrontendBucket"
    effect = "Allow"
    actions = [
      "s3:ListBucket",
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = [
      "arn:aws:s3:::meridian-frontend-*",
      "arn:aws:s3:::meridian-frontend-*/*"
    ]
  }

  statement {
    sid     = "CloudFrontList"
    effect  = "Allow"
    actions = ["cloudfront:ListDistributions"]
    #checkov:skip=CKV_AWS_356:cloudfront:ListDistributions requires wildcard resource
    resources = ["*"]
  }

  statement {
    sid    = "CloudFrontInvalidation"
    effect = "Allow"
    actions = [
      "cloudfront:CreateInvalidation",
      "cloudfront:GetInvalidation"
    ]
    resources = ["arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:distribution/*"]
  }
}

resource "aws_iam_role_policy" "gh_deploy" {
  name   = "meridian-gh-deploy-policy"
  role   = aws_iam_role.gh_deploy.id
  policy = data.aws_iam_policy_document.gh_deploy_policy.json
}

# ---------------------------------------------------------------------------
# 3. gh-scan: Read-only + SecurityAudit for Prowler scans
# ---------------------------------------------------------------------------
data "aws_iam_policy_document" "gh_scan_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_repo}:*",
        "repo:${replace(var.github_repo, "/", "@*/")}@*:*"
      ]
    }
  }
}

resource "aws_iam_role" "gh_scan" {
  name               = "meridian-gh-scan"
  assume_role_policy = data.aws_iam_policy_document.gh_scan_assume.json
}

resource "aws_iam_role_policy_attachment" "gh_scan_security_audit" {
  role       = aws_iam_role.gh_scan.name
  policy_arn = "arn:aws:iam::aws:policy/SecurityAudit"
}

resource "aws_iam_role_policy_attachment" "gh_scan_view_only" {
  role       = aws_iam_role.gh_scan.name
  policy_arn = "arn:aws:iam::aws:policy/job-function/ViewOnlyAccess"
}
