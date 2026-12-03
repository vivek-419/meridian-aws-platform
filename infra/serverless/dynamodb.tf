resource "aws_dynamodb_table" "orders" {
  name         = "meridian-orders"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "order_id"

  attribute {
    name = "order_id"
    type = "S"
  }

  attribute {
    name = "user_sub"
    type = "S"
  }

  global_secondary_index {
    name            = "user_sub-index"
    hash_key        = "user_sub"
    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled     = true
    kms_key_arn = local.kms_key_arn
  }
}
