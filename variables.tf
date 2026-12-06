variable "aws_region" {
  description = "Região da API e das Lambdas (precisa ser a mesma das Lambdas)."
  type        = string
  default     = "sa-east-1"
}

variable "project" {
  description = "Prefixo dos nomes dos recursos."
  type        = string
  default     = "carvimat"
}

variable "stage_name" {
  description = "Stage da API (vira o prefixo da URL, ex. /v1)."
  type        = string
  default     = "v1"
}

variable "services" {
  description = <<-EOT
    Um item por Lambda atrás do gateway. Cada contrato OpenAPI em openapi/ tem
    suas rotas ligadas (aws_proxy) à Lambda indicada.
  EOT
  type = map(object({
    openapi_file         = string
    lambda_function_name = string
  }))
}

variable "cors_allow_origin" {
  description = "Origem liberada nos erros gerados pelo próprio gateway (4XX/5XX)."
  type        = string
  default     = "*"
}

variable "throttling_rate_limit" {
  description = "Requisições por segundo, em média, por stage."
  type        = number
  default     = 20
}

variable "throttling_burst_limit" {
  description = "Pico de requisições simultâneas por stage."
  type        = number
  default     = 40
}

variable "tags" {
  description = "Tags extras aplicadas a todos os recursos."
  type        = map(string)
  default     = {}
}
