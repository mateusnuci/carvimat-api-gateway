output "api_id" {
  description = "ID da REST API."
  value       = aws_api_gateway_rest_api.this.id
}

output "invoke_url" {
  description = "URL base para o app e o Agent (ex. <invoke_url>/treinos)."
  value       = aws_api_gateway_stage.this.invoke_url
}

output "execution_arn" {
  description = "ARN de execução (para permissões de outras Lambdas)."
  value       = aws_api_gateway_rest_api.this.execution_arn
}

output "routes" {
  description = "Rotas publicadas, por serviço."
  value       = { for name, spec in local.specs : name => sort(keys(spec.paths)) }
}
