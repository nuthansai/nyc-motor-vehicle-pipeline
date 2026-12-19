resource "aws_s3_bucket" "nyc_motor_vehicle_pipeline" {
    bucket = var.s3_bucket_name
    force_destroy = true
    
}

resource "aws_s3_bucket_public_access_block" "nyc_mvc_policy" {
  bucket = aws_s3_bucket.nyc_motor_vehicle_pipeline.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "dlt_trust_policy" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${var.aws_account_id}:user/${var.aws_user_name}"]
    }
  }
}

resource "aws_iam_role" "DltRole" {
  name               = "DltRole"
  assume_role_policy = data.aws_iam_policy_document.dlt_trust_policy.json
  
}


data "aws_iam_policy_document" "dlt_s3_policy" {
  statement {
    sid    = "DltBucketAccess"
    effect = "Allow"

    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:GetObjectAttributes",
      "s3:ListBucket",
      "s3:GetBucketLocation"
    ]

    resources = [
      "arn:aws:s3:::${var.s3_bucket_name}",
      "arn:aws:s3:::${var.s3_bucket_name}/*"
    ]
  }

  statement {
    sid    = "AthenaWorkgroupAccess"
    effect = "Allow"

    actions = [
      "athena:StartQueryExecution",
      "athena:GetQueryExecution",
      "athena:GetQueryResults",
      "athena:GetWorkGroup",
      "athena:StopQueryExecution"
    ]

    resources = [
      aws_athena_workgroup.nyc_athena_wg.arn
    ]
  }

  statement {
    sid    = "GlueCatalogAccess"
    effect = "Allow"

    actions = [
      "glue:CreateDatabase",
      "glue:GetDatabase",
      "glue:GetDatabases",
      "glue:CreateTable",
      "glue:UpdateTable",
      "glue:DeleteTable",
      "glue:GetTable",
      "glue:GetTables",
      "glue:GetPartitions"
    ]

    resources = ["*"]
  }
}


resource "aws_iam_policy" "allow_access_from_dlt_script" {
  name = "allow-access-from-dlt-script"

  policy = data.aws_iam_policy_document.dlt_s3_policy.json
}

resource "aws_iam_role_policy_attachment" "name" {
  role = aws_iam_role.DltRole.name
  policy_arn = aws_iam_policy.allow_access_from_dlt_script.arn
}

resource "aws_iam_user_policy_attachment" "user_dlt_access" {
  user       = "${var.aws_user_name}"
  policy_arn = aws_iam_policy.allow_access_from_dlt_script.arn
}


resource "aws_athena_workgroup" "nyc_athena_wg" {
  name = "nyc-athena-workgroup"
  force_destroy = true

  configuration {
    enforce_workgroup_configuration    = true
    bytes_scanned_cutoff_per_query  = 1073741824 # 1 GB safety limit per query
    

    result_configuration {
      output_location = "s3://${var.s3_bucket_name}/athena-query-results/"

      encryption_configuration {
        encryption_option = "SSE_S3"
      }

    }
  }
}

