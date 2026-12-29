output "api_url" {
  value = aws_apigatewayv2_api.this.api_endpoint
}

output "api_id" {
  value = aws_apigatewayv2_api.this.id
}

output "function_names" {
  value = { for key, function in aws_lambda_function.this : key => function.function_name }
}
